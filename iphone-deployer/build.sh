#!/bin/sh
# Compiles the Java backend into java/deployer.jar, then packages and installs the extension.
set -e
cd "$(dirname "$0")"
rm -rf java/out
javac --release 21 -d java/out java/src/*.java
jar --create --file java/deployer.jar --main-class Deployer -C java/out .
npx -y @vscode/vsce@3.2.1 package --allow-missing-repository -o iphone-deployer.vsix
code --install-extension iphone-deployer.vsix --force
