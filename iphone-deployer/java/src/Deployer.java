import java.io.BufferedReader;
import java.io.File;
import java.io.FileDescriptor;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.PrintStream;
import java.io.Reader;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.stream.Collectors;

/**
 * Java backend for the iPhone Deployer panel. The VS Code extension sends one JSON
 * command per line on stdin; this program answers with JSON lines on stdout
 * (panel state, build log, and requests such as "open a terminal").
 */
public final class Deployer {
    private static final class StepFailed extends Exception {
        StepFailed(String message) {
            super(message);
        }
    }

    private final PrintStream out;
    private Path root;
    private String developmentTeam = "";

    private Map<String, Object> env;
    private Map<String, Object> project;
    private List<Map<String, Object>> devices = List.of();
    private boolean loading = true;
    private Map<String, Object> running;
    private Map<String, Object> lastResult;
    private final Map<String, Object> selection = new LinkedHashMap<>(Map.of("configuration", "Debug"));

    private volatile Process child;
    private volatile boolean cancelled;

    private Deployer(PrintStream out) {
        this.out = out;
    }

    @SuppressWarnings("unchecked")
    public static void main(String[] args) throws IOException {
        PrintStream protocol = new PrintStream(new FileOutputStream(FileDescriptor.out), true, StandardCharsets.UTF_8);
        System.setOut(System.err); // stdout carries the protocol, so keep stray prints off it.
        Deployer deployer = new Deployer(protocol);

        BufferedReader in = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.UTF_8));
        for (String line; (line = in.readLine()) != null; ) {
            if (line.isBlank()) continue;
            try {
                deployer.handle((Map<String, Object>) Json.parse(line));
            } catch (RuntimeException e) {
                deployer.notify("error", "iPhone Deployer backend error: " + e);
            }
        }
        // stdin closed: VS Code is gone, so stop any running build too.
        deployer.stop();
        System.exit(0);
    }

    @SuppressWarnings("unchecked")
    private void handle(Map<String, Object> msg) {
        switch (String.valueOf(msg.get("type"))) {
            case "init" -> {
                synchronized (this) {
                    String r = (String) msg.get("root");
                    root = r == null ? null : Path.of(r);
                    developmentTeam = Objects.toString(msg.get("developmentTeam"), "");
                    if (msg.get("selection") instanceof Map<?, ?> saved) {
                        saved.forEach((k, v) -> selection.put((String) k, v));
                    }
                }
                background(this::refresh);
            }
            case "refresh" -> background(this::refresh);
            case "run" -> background(() -> deploy(false));
            case "build" -> background(() -> deploy(true));
            case "stop" -> stop();
            case "select" -> select((Map<String, Object>) msg.get("selection"));
            case "setTeam" -> developmentTeam = Objects.toString(msg.get("developmentTeam"), "");
            case "openSimulator" -> Shell.exec(null, "open", "-a", "Simulator");
            case "finishXcodeSetup" -> terminal("Xcode setup",
                    "sudo xcode-select -s " + Environment.XCODE_DEVELOPER_DIR
                            + " && sudo xcodebuild -license accept && sudo xcodebuild -runFirstLaunch",
                    null);
            case "downloadIOS" -> terminal("iOS Simulator download", "xcodebuild -downloadPlatform iOS", null);
            default -> { }
        }
    }

    private static void background(Runnable task) {
        Thread t = new Thread(task);
        t.setDaemon(true);
        t.start();
    }

    // ---- State ----

    private void refresh() {
        synchronized (this) {
            loading = true;
        }
        postState();
        Map<String, Object> newEnv = Environment.check();
        Map<String, Object> newProject = ProjectDetector.detect(root);
        List<Map<String, Object>> newDevices = Devices.list();
        synchronized (this) {
            env = newEnv;
            project = newProject;
            devices = newDevices;
            loading = false;
            fixSelection();
        }
        postState();
    }

    private synchronized void select(Map<String, Object> changes) {
        selection.putAll(changes);
        send(Json.obj("type", "saveSelection", "selection", new LinkedHashMap<>(selection)));
        postState();
    }

    // Keep the saved selection when it still exists, otherwise pick a sensible default.
    private void fixSelection() {
        if (selectedDevice() == null) {
            Map<String, Object> pick = devices.stream()
                    .filter(d -> "device".equals(d.get("kind")) && "Connected".equals(d.get("state")))
                    .findFirst()
                    .or(() -> devices.stream().filter(d -> "Booted".equals(d.get("state"))).findFirst())
                    .or(() -> devices.stream().findFirst())
                    .orElse(null);
            selection.put("deviceId", pick == null ? null : pick.get("id"));
        }
        if (project != null && "xcode".equals(project.get("kind"))) {
            List<?> schemes = (List<?>) project.get("schemes");
            if (!schemes.contains(selection.get("scheme"))) {
                selection.put("scheme", schemes.isEmpty() ? null : schemes.get(0));
            }
        }
        selection.putIfAbsent("configuration", "Debug");
    }

    private Map<String, Object> selectedDevice() {
        return devices.stream()
                .filter(d -> Objects.equals(d.get("id"), selection.get("deviceId")))
                .findFirst()
                .orElse(null);
    }

    private synchronized void postState() {
        send(Json.obj("type", "state", "state", Json.obj(
                "loading", loading,
                "env", env,
                "project", project,
                "devices", devices,
                "running", running,
                "lastResult", lastResult,
                "selection", new LinkedHashMap<>(selection))));
    }

    // ---- Messages to VS Code ----

    private synchronized void send(Map<String, Object> msg) {
        out.println(Json.write(msg));
    }

    private void log(String text) {
        send(Json.obj("type", "log", "text", text));
    }

    private void notify(String level, String message) {
        send(Json.obj("type", "notify", "level", level, "message", message));
    }

    private void terminal(String name, String command, String cwd) {
        send(Json.obj("type", "terminal", "name", name, "command", command, "cwd", cwd,
                "env", new LinkedHashMap<>(Shell.extraEnv)));
    }

    // ---- Build & deploy ----

    private void deploy(boolean buildOnly) {
        Map<String, Object> proj;
        Map<String, Object> device;
        String scheme;
        String configuration;
        synchronized (this) {
            if (running != null) return;
            proj = project;
            device = selectedDevice();
            if (proj == null) {
                notify("warning", "No iOS app found in this workspace.");
                return;
            }
            if (device == null) {
                notify("warning", "Pick an iPhone or simulator first.");
                return;
            }
            if (!"xcode".equals(proj.get("kind"))) {
                runInTerminal(proj, device);
                return;
            }
            if (env == null || !Boolean.TRUE.equals(env.get("xcodeReady"))) {
                notify("error", "Xcode is not set up yet. See the setup steps in the iPhone Deployer panel.");
                return;
            }
            scheme = (String) selection.get("scheme");
            configuration = (String) selection.get("configuration");
            if (scheme == null) {
                notify("warning", "This Xcode project has no shared scheme to build.");
                return;
            }
            cancelled = false;
            lastResult = null;
            running = Json.obj("step", "Starting");
        }

        send(Json.obj("type", "clearLog"));
        long started = System.nanoTime();
        try {
            runXcode(proj, device, scheme, configuration, buildOnly);
            long secs = Math.round((System.nanoTime() - started) / 1e9);
            String message = buildOnly ? "Built in " + secs + "s" : "Launched on " + device.get("name") + " in " + secs + "s";
            synchronized (this) {
                lastResult = Json.obj("ok", true, "message", message);
            }
        } catch (StepFailed e) {
            synchronized (this) {
                lastResult = Json.obj("ok", false, "message", e.getMessage());
            }
            log("\n✗ " + e.getMessage() + "\n");
        } finally {
            synchronized (this) {
                running = null;
            }
            postState();
        }
    }

    private void runInTerminal(Map<String, Object> proj, Map<String, Object> device) {
        String kind = (String) proj.get("kind");
        String udid = Shell.quote((String) device.get("udid"));
        if ("flutter".equals(kind) && (env == null || !Boolean.TRUE.equals(env.get("flutterFound")))) {
            notify("error", "Flutter is not installed or not on your PATH.");
            return;
        }
        String command = switch (kind) {
            case "flutter" -> "flutter run -d " + udid;
            case "expo" -> "npx expo run:ios --device " + udid;
            default -> "npx react-native run-ios --udid " + udid;
        };
        terminal("Run on " + device.get("name"), command, (String) proj.get("root"));
    }

    private void runXcode(Map<String, Object> proj, Map<String, Object> device, String scheme,
                          String configuration, boolean buildOnly) throws StepFailed {
        File cwd = new File((String) proj.get("root"));
        boolean isSim = "simulator".equals(device.get("kind"));
        String udid = (String) device.get("udid");
        Map<?, ?> container = (Map<?, ?>) proj.get("container");

        List<String> baseArgs = new ArrayList<>(List.of(
                (String) container.get("flag"), (String) container.get("path"),
                "-scheme", scheme,
                "-configuration", configuration,
                "-destination", "id=" + udid,
                "-derivedDataPath", Path.of((String) proj.get("root"), ".build", "iphone-deployer").toString()));
        if (!isSim) {
            baseArgs.add("-allowProvisioningUpdates");
            if (!developmentTeam.isBlank()) baseArgs.add("DEVELOPMENT_TEAM=" + developmentTeam);
        }

        setStep("Building " + scheme);
        spawnStep(cwd, withArgs(baseArgs, "xcodebuild", "build"));
        if (buildOnly) return;

        setStep("Locating app");
        Shell.Result settings = Shell.exec(cwd, withArgs(baseArgs, "xcodebuild", "-showBuildSettings", "-json"));
        Map<?, ?> app = null;
        try {
            if (Json.parse(settings.stdout()) instanceof List<?> targets) {
                for (Object t : targets) {
                    if ("app".equals(Json.str(t, "buildSettings", "WRAPPER_EXTENSION"))) {
                        app = (Map<?, ?>) Json.get(t, "buildSettings");
                        break;
                    }
                }
            }
        } catch (RuntimeException e) {
            // Handled below as "no .app".
        }
        if (app == null) throw new StepFailed("Scheme \"" + scheme + "\" does not produce an .app");
        String appPath = Path.of((String) app.get("TARGET_BUILD_DIR"), (String) app.get("FULL_PRODUCT_NAME")).toString();
        String bundleId = (String) app.get("PRODUCT_BUNDLE_IDENTIFIER");

        if (isSim) {
            setStep("Booting " + device.get("name"));
            Shell.exec(null, "xcrun", "simctl", "boot", udid); // Fails harmlessly if already booted.
            Shell.exec(null, "open", "-a", "Simulator");
            setStep("Installing");
            spawnStep(null, "xcrun", "simctl", "install", udid, appPath);
            setStep("Launching");
            spawnStep(null, "xcrun", "simctl", "launch", udid, bundleId);
        } else {
            String id = (String) device.get("id");
            setStep("Installing on " + device.get("name"));
            spawnStep(null, "xcrun", "devicectl", "device", "install", "app", "--device", id, appPath);
            setStep("Launching");
            spawnStep(null, "xcrun", "devicectl", "device", "process", "launch", "--device", id, bundleId);
        }
    }

    private static String[] withArgs(List<String> args, String... head) {
        List<String> all = new ArrayList<>(List.of(head));
        all.addAll(args);
        return all.toArray(String[]::new);
    }

    private void setStep(String step) {
        synchronized (this) {
            running = Json.obj("step", step);
        }
        log("\n▸ " + step + "\n");
        postState();
    }

    // Streams a command's output into the log; throws on a non-zero exit or Stop.
    private void spawnStep(File cwd, String... command) throws StepFailed {
        if (cancelled) throw new StepFailed("Stopped");
        log("$ " + Arrays.stream(command)
                .map(a -> a.matches(".*[\\s'\"].*") ? Shell.quote(a) : a)
                .collect(Collectors.joining(" ")) + "\n");
        try {
            ProcessBuilder pb = Shell.builder(cwd, List.of(command)).redirectErrorStream(true);
            pb.environment().put("NSUnbufferedIO", "YES");
            Process p = pb.start();
            child = p;
            try (Reader reader = new InputStreamReader(p.getInputStream(), StandardCharsets.UTF_8)) {
                char[] buf = new char[8192];
                for (int n; (n = reader.read(buf)) > 0; ) log(new String(buf, 0, n));
            }
            int code = p.waitFor();
            child = null;
            if (cancelled) throw new StepFailed("Stopped");
            if (code != 0) throw new StepFailed(Path.of(command[0]).getFileName() + " exited with code " + code);
        } catch (IOException e) {
            throw new StepFailed(cancelled ? "Stopped" : e.getMessage());
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new StepFailed("Interrupted");
        }
    }

    private void stop() {
        cancelled = true;
        Process p = child;
        if (p != null) p.destroy();
    }
}
