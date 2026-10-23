# iPhone Deployer

Sidebar panel to build and run your app on an iPhone or iOS Simulator.

- `java/src/` — the deploy logic (Java): finds devices and your app, builds, installs, launches.
- `extension.js` — thin JavaScript layer VS Code requires; shows the panel and relays messages to Java.
- `media/` — the panel's look (HTML/CSS) and button handling.

After editing any file, run `./build.sh` and reload the VS Code window.
