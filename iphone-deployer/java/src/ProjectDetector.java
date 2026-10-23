import java.io.IOException;
import java.nio.file.FileVisitOption;
import java.nio.file.FileVisitResult;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.SimpleFileVisitor;
import java.nio.file.attribute.BasicFileAttributes;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.EnumSet;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

/** Finds the app in the workspace: Flutter, Expo, React Native, or an Xcode project. */
final class ProjectDetector {
    private static final Set<String> SKIP_DIRS = Set.of("node_modules", "Pods", ".build", "DerivedData", ".git");
    private static final int MAX_DEPTH = 6;

    static Map<String, Object> detect(Path root) {
        if (root == null) return null;
        String folderName = root.getFileName().toString();

        if (Files.exists(root.resolve("pubspec.yaml"))) {
            return Json.obj("kind", "flutter", "root", root.toString(), "label", folderName);
        }

        Path pkgPath = root.resolve("package.json");
        if (Files.exists(pkgPath)) {
            try {
                Object pkg = Json.parse(Files.readString(pkgPath));
                Map<Object, Object> deps = new HashMap<>();
                for (String key : List.of("dependencies", "devDependencies")) {
                    if (Json.get(pkg, key) instanceof Map<?, ?> m) deps.putAll(m);
                }
                String name = Json.str(pkg, "name") != null ? Json.str(pkg, "name") : folderName;
                if (deps.containsKey("expo")) return Json.obj("kind", "expo", "root", root.toString(), "label", name);
                if (deps.containsKey("react-native")) {
                    return Json.obj("kind", "react-native", "root", root.toString(), "label", name);
                }
            } catch (IOException | RuntimeException e) {
                // Malformed package.json: fall through to Xcode detection.
            }
        }

        List<Path> workspaces = new ArrayList<>();
        List<Path> projects = new ArrayList<>();
        try {
            Files.walkFileTree(root, EnumSet.noneOf(FileVisitOption.class), MAX_DEPTH, new SimpleFileVisitor<>() {
                @Override
                public FileVisitResult preVisitDirectory(Path dir, BasicFileAttributes attrs) {
                    String name = dir.getFileName().toString();
                    if (SKIP_DIRS.contains(name)) return FileVisitResult.SKIP_SUBTREE;
                    if (name.endsWith(".xcworkspace")) {
                        workspaces.add(dir);
                        return FileVisitResult.SKIP_SUBTREE;
                    }
                    // Skipping the inside also ignores the project.xcworkspace every .xcodeproj contains.
                    if (name.endsWith(".xcodeproj")) {
                        projects.add(dir);
                        return FileVisitResult.SKIP_SUBTREE;
                    }
                    return FileVisitResult.CONTINUE;
                }

                @Override
                public FileVisitResult visitFileFailed(Path file, IOException e) {
                    return FileVisitResult.CONTINUE;
                }
            });
        } catch (IOException e) {
            return null;
        }

        // Prefer a workspace (it includes CocoaPods/SPM setup), and the shallowest one.
        Comparator<Path> shallowestFirst = Comparator.comparingInt(Path::getNameCount);
        workspaces.sort(shallowestFirst);
        projects.sort(shallowestFirst);
        Map<String, Object> container = !workspaces.isEmpty()
                ? Json.obj("flag", "-workspace", "path", workspaces.get(0).toString())
                : !projects.isEmpty() ? Json.obj("flag", "-project", "path", projects.get(0).toString()) : null;
        if (container == null) return null;

        List<Object> schemes = new ArrayList<>();
        Shell.Result list = Shell.exec(null, "xcodebuild", "-list", "-json",
                (String) container.get("flag"), (String) container.get("path"));
        try {
            Object json = Json.parse(list.stdout());
            Object info = Json.get(json, "workspace") != null ? Json.get(json, "workspace") : Json.get(json, "project");
            if (Json.get(info, "schemes") instanceof List<?> s) schemes.addAll(s);
        } catch (RuntimeException e) {
            // xcodebuild unavailable or project unreadable; the panel shows no schemes.
        }

        return Json.obj(
                "kind", "xcode", "root", root.toString(),
                "label", Path.of((String) container.get("path")).getFileName().toString(),
                "container", container, "schemes", schemes);
    }
}
