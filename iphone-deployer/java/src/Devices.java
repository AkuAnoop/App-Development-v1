import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** Lists connected iPhones (via devicectl) and iPhone simulators (via simctl). */
final class Devices {
    private static final Pattern IOS_RUNTIME = Pattern.compile("iOS-(\\d+)-(\\d+)");

    static List<Map<String, Object>> list() {
        List<Map<String, Object>> all = new ArrayList<>(physical());
        all.addAll(simulators());
        return all;
    }

    static List<Map<String, Object>> simulators() {
        List<Map<String, Object>> sims = new ArrayList<>();
        Shell.Result r = Shell.exec(null, "xcrun", "simctl", "list", "devices", "available", "-j");
        if (!r.ok()) return sims;
        if (!(Json.get(Json.parse(r.stdout()), "devices") instanceof Map<?, ?> byRuntime)) return sims;

        for (Map.Entry<?, ?> entry : byRuntime.entrySet()) {
            Matcher m = IOS_RUNTIME.matcher(String.valueOf(entry.getKey()));
            if (!m.find() || !(entry.getValue() instanceof List<?> devices)) continue;
            int major = Integer.parseInt(m.group(1));
            int minor = Integer.parseInt(m.group(2));
            for (Object d : devices) {
                String name = Json.str(d, "name");
                if (name == null || !name.contains("iPhone")) continue;
                String udid = Json.str(d, "udid");
                sims.add(Json.obj(
                        "id", udid, "udid", udid, "name", name, "kind", "simulator",
                        "os", "iOS " + major + "." + minor, "osSort", major * 100 + minor,
                        "state", Json.str(d, "state")));
            }
        }
        sims.sort(Comparator.comparingInt((Map<String, Object> d) -> -(Integer) d.get("osSort"))
                .thenComparing(d -> (String) d.get("name")));
        return sims;
    }

    static List<Map<String, Object>> physical() {
        Path tmp = null;
        try {
            tmp = Files.createTempFile("iphone-deployer", ".json");
            Shell.Result r = Shell.exec(null, "xcrun", "devicectl", "list", "devices", "--json-output", tmp.toString());
            if (!r.ok()) return List.of();
            if (!(Json.get(Json.parse(Files.readString(tmp)), "result", "devices") instanceof List<?> devices)) {
                return List.of();
            }

            List<Map<String, Object>> phones = new ArrayList<>();
            for (Object d : devices) {
                if (!"iOS".equals(Json.str(d, "hardwareProperties", "platform"))) continue;
                // Newer devicectl also lists booted simulators; those come from simctl instead.
                if ("simulated".equals(Json.str(d, "hardwareProperties", "reality"))) continue;
                String state = "connected".equals(Json.str(d, "connectionProperties", "tunnelState")) ? "Connected"
                        : "paired".equals(Json.str(d, "connectionProperties", "pairingState")) ? "Paired"
                        : "Not paired";
                String name = Json.str(d, "deviceProperties", "name");
                String osVersion = Json.str(d, "deviceProperties", "osVersionNumber");
                phones.add(Json.obj(
                        "id", Json.str(d, "identifier"),
                        "udid", Json.str(d, "hardwareProperties", "udid"),
                        "kind", "device",
                        "name", name != null ? name : "iPhone",
                        "os", osVersion != null ? "iOS " + osVersion : "iOS",
                        "state", state));
            }
            return phones;
        } catch (IOException | RuntimeException e) {
            return List.of();
        } finally {
            if (tmp != null) {
                try {
                    Files.deleteIfExists(tmp);
                } catch (IOException ignored) {
                    // Temp file cleanup is best effort.
                }
            }
        }
    }
}
