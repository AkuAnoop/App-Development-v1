import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;

/** Checks whether Xcode, the iOS Simulator runtime and Flutter are ready to use. */
final class Environment {
    static final String XCODE_DEVELOPER_DIR = "/Applications/Xcode.app/Contents/Developer";

    // When xcode-select still points at the Command Line Tools, use Xcode.app directly
    // for every command we run, so no sudo switch is needed.
    static void preferXcodeApp() {
        if (System.getenv("DEVELOPER_DIR") != null || Shell.extraEnv.containsKey("DEVELOPER_DIR")) return;
        String devDir = Shell.exec(null, "xcode-select", "-p").stdout().trim();
        if (devDir.contains("CommandLineTools") && Files.isDirectory(Path.of(XCODE_DEVELOPER_DIR))) {
            Shell.extraEnv.put("DEVELOPER_DIR", XCODE_DEVELOPER_DIR);
        }
    }

    // Xcode 27 replaced Simulator.app with DeviceHub.app, which shows simulators too.
    static void openSimulatorApp() {
        if (Shell.exec(null, "open", "-a", "Simulator").ok()) return;
        Shell.exec(null, "open", "/Applications/Xcode.app/Contents/Applications/DeviceHub.app");
    }

    static Map<String, Object> check() {
        preferXcodeApp();
        Shell.Result xcodebuild = Shell.exec(null, "xcodebuild", "-version");
        Shell.Result firstLaunch = Shell.exec(null, "xcodebuild", "-checkFirstLaunchStatus");
        Shell.Result runtimes = Shell.exec(null, "xcrun", "simctl", "list", "runtimes", "-j");
        Shell.Result flutter = Shell.exec(null, "/bin/sh", "-lc", "command -v flutter");

        boolean iosRuntimeFound = false;
        try {
            if (Json.get(Json.parse(runtimes.stdout()), "runtimes") instanceof List<?> list) {
                iosRuntimeFound = list.stream().anyMatch(r ->
                        "iOS".equals(Json.str(r, "platform")) && Boolean.TRUE.equals(Json.get(r, "isAvailable")));
            }
        } catch (RuntimeException e) {
            // simctl unavailable; treated as no runtime.
        }

        return Json.obj(
                "xcodeReady", xcodebuild.ok(),
                "xcodeVersion", xcodebuild.ok() ? xcodebuild.stdout().lines().findFirst().orElse("") : null,
                "xcodeAppFound", Files.isDirectory(Path.of("/Applications/Xcode.app")),
                "firstLaunchDone", firstLaunch.ok(),
                "iosRuntimeFound", iosRuntimeFound,
                "flutterFound", flutter.ok());
    }
}
