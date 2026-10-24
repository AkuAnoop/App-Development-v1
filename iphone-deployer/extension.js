// VS Code only runs extensions in JavaScript, so this file just hosts the panel.
// All the deploy logic lives in the Java backend (java/src/Deployer.java), which
// this file starts and talks to with one JSON message per line.
const vscode = require('vscode');
const cp = require('child_process');
const crypto = require('crypto');
const readline = require('readline');

const XCODE_APP_STORE_URL = 'https://apps.apple.com/app/xcode/id497799835';

class DeployerPanel {
  constructor(context) {
    this.context = context;
    this.view = null;
    this.state = null;
    this.logBuffer = [];
    this.logTimer = null;
    this.output = vscode.window.createOutputChannel('iPhone Deployer');
    this.statusItem = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Left, 50);
    this.statusItem.command = 'iphoneDeployer.run';
    this.statusItem.text = '$(device-mobile) iPhone';
    this.statusItem.show();
    context.subscriptions.push(this.output, this.statusItem, { dispose: () => this.backend?.kill() });
    this.startBackend();
  }

  startBackend() {
    const jar = vscode.Uri.joinPath(this.context.extensionUri, 'java', 'deployer.jar').fsPath;
    this.backend = cp.spawn('java', ['-jar', jar]);
    this.backend.on('error', (err) => {
      vscode.window.showErrorMessage(`iPhone Deployer needs Java 21 or newer: ${err.message}`);
    });
    this.backend.on('exit', (code) => { try { this.output.appendLine(`[backend exited with code ${code}]`); } catch { /* Output closed during reload. */ } });
    this.backend.stderr.on('data', (d) => this.output.append(String(d)));
    readline.createInterface({ input: this.backend.stdout }).on('line', (line) => {
      try {
        this.onBackendMessage(JSON.parse(line));
      } catch (err) {
        this.output.appendLine(`[bad backend message] ${line}`);
      }
    });
    this.sendInit();
  }

  sendInit() {
    this.send({
      type: 'init',
      root: vscode.workspace.workspaceFolders?.[0]?.uri.fsPath ?? null,
      developmentTeam: vscode.workspace.getConfiguration('iphoneDeployer').get('developmentTeam'),
      selection: this.context.workspaceState.get('iphoneDeployer.selection'),
    });
  }

  send(msg) {
    if (this.backend?.stdin.writable) this.backend.stdin.write(JSON.stringify(msg) + '\n');
  }

  onBackendMessage(msg) {
    switch (msg.type) {
      case 'state':
        this.state = msg.state;
        this.updateStatusBar();
        this.view?.webview.postMessage(msg);
        break;
      case 'log':
        this.log(msg.text);
        break;
      case 'clearLog':
        this.output.clear();
        this.view?.webview.postMessage(msg);
        break;
      case 'saveSelection':
        this.context.workspaceState.update('iphoneDeployer.selection', msg.selection);
        break;
      case 'terminal': {
        const terminal = vscode.window.createTerminal({ name: msg.name, cwd: msg.cwd ?? undefined, env: msg.env });
        terminal.show();
        terminal.sendText(msg.command);
        break;
      }
      case 'notify':
        (msg.level === 'error' ? vscode.window.showErrorMessage : vscode.window.showWarningMessage)(msg.message);
        break;
    }
  }

  resolveWebviewView(view) {
    this.view = view;
    view.webview.options = {
      enableScripts: true,
      localResourceRoots: [vscode.Uri.joinPath(this.context.extensionUri, 'media')],
    };
    view.webview.html = this.html(view.webview);
    view.webview.onDidReceiveMessage((msg) => this.onPanelMessage(msg));
  }

  // Buttons that only need VS Code are handled here; everything else goes to Java.
  onPanelMessage(msg) {
    switch (msg.type) {
      case 'ready':
        if (this.state) this.view.webview.postMessage({ type: 'state', state: this.state });
        break;
      case 'showLog':
        this.output.show(true);
        break;
      case 'getXcode':
        vscode.env.openExternal(vscode.Uri.parse(XCODE_APP_STORE_URL));
        break;
      case 'openSettings':
        vscode.commands.executeCommand('workbench.action.openSettings', 'iphoneDeployer');
        break;
      default:
        this.send(msg);
    }
  }

  updateStatusBar() {
    const { running, devices, selection } = this.state;
    const device = devices.find((d) => d.id === selection.deviceId);
    this.statusItem.text = running
      ? `$(sync~spin) ${running.step}`
      : `$(device-mobile) ${device ? device.name : 'iPhone'}`;
    this.statusItem.tooltip = device ? `Run on ${device.name} (${device.os})` : 'iPhone Deployer';
  }

  log(text) {
    this.output.append(text);
    this.logBuffer.push(text);
    if (!this.logTimer) {
      this.logTimer = setTimeout(() => {
        this.view?.webview.postMessage({ type: 'log', text: this.logBuffer.join('') });
        this.logBuffer = [];
        this.logTimer = null;
      }, 150);
    }
  }

  html(webview) {
    const nonce = crypto.randomBytes(16).toString('base64');
    const media = (f) => webview.asWebviewUri(vscode.Uri.joinPath(this.context.extensionUri, 'media', f));
    return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src ${webview.cspSource}; script-src 'nonce-${nonce}';">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <link href="${media('panel.css')}" rel="stylesheet">
  <title>iPhone Deployer</title>
</head>
<body>
  <div id="app"></div>
  <section class="log-section">
    <div class="section-head"><span>Output</span><button class="link" data-action="showLog">Full log</button></div>
    <pre id="log"></pre>
  </section>
  <script nonce="${nonce}" src="${media('panel.js')}"></script>
</body>
</html>`;
  }
}

function activate(context) {
  const panel = new DeployerPanel(context);
  context.subscriptions.push(
    vscode.window.registerWebviewViewProvider('iphoneDeployer.panel', panel),
    vscode.commands.registerCommand('iphoneDeployer.run', () => panel.send({ type: 'run' })),
    vscode.commands.registerCommand('iphoneDeployer.build', () => panel.send({ type: 'build' })),
    vscode.commands.registerCommand('iphoneDeployer.stop', () => panel.send({ type: 'stop' })),
    vscode.commands.registerCommand('iphoneDeployer.refresh', () => panel.send({ type: 'refresh' })),
    vscode.workspace.onDidChangeWorkspaceFolders(() => panel.sendInit()),
    vscode.workspace.onDidChangeConfiguration((e) => {
      if (e.affectsConfiguration('iphoneDeployer.developmentTeam')) {
        panel.send({
          type: 'setTeam',
          developmentTeam: vscode.workspace.getConfiguration('iphoneDeployer').get('developmentTeam'),
        });
      }
    }),
  );
}

function deactivate() {}

module.exports = { activate, deactivate };
