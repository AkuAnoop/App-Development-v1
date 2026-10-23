import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/** Runs macOS command-line tools (xcodebuild, xcrun, open, ...). */
final class Shell {
    record Result(boolean ok, String stdout) {}

    /** Extra environment variables for every command we run, e.g. DEVELOPER_DIR. */
    static final Map<String, String> extraEnv = new ConcurrentHashMap<>();

    static ProcessBuilder builder(File cwd, List<String> command) {
        ProcessBuilder pb = new ProcessBuilder(command);
        if (cwd != null) pb.directory(cwd);
        pb.environment().putAll(extraEnv);
        return pb;
    }

    /** Runs a command to completion and never throws; callers check ok(). */
    static Result exec(File cwd, String... command) {
        try {
            Process p = builder(cwd, List.of(command))
                    .redirectError(ProcessBuilder.Redirect.DISCARD)
                    .start();
            String out = new String(p.getInputStream().readAllBytes(), StandardCharsets.UTF_8);
            return new Result(p.waitFor() == 0, out);
        } catch (IOException e) {
            return new Result(false, "");
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return new Result(false, "");
        }
    }

    static String quote(String s) {
        return "'" + s.replace("'", "'\\''") + "'";
    }
}
