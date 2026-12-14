# LISD Student Hub

An iOS app for Leander ISD students and parents that puts district tools and grades in one place. It is called School Hub in the code. This is a personal project and not an official Leander ISD app.

<!-- Add a screenshot here, for example: ![School Hub home screen](screenshot.png) -->

## What it does

- **Onboarding:** pick whether you're a student or a parent and choose your school from every Leander ISD campus.
- **Grades:** signs in to Home Access Center and reads your courses, averages, assignments (graded, missing, excused), GPA and attendance.
- **Grade tools:** a course detail screen and a "What do I need?" / "What if" calculator for upcoming scores.
- **Grade summary:** a short written summary of strongest and weakest classes and missing work. On devices with Apple Intelligence it can rewrite the summary with the on-device model, so nothing leaves the iPhone.
- **Browse and search:** district resources grouped by category (academics, learning platforms, transportation, meals, forms and more), opened in an in-app browser.
- **Accounts:** a local School Hub account. Passwords are stored as salted PBKDF2 hashes in the iOS Keychain, and the Home Access Center login is also kept in the Keychain.

## Tech

Swift and SwiftUI, Keychain Services, Apple Foundation Models (optional). The `iphone-deployer` folder is a VS Code extension with a Java backend and a small JavaScript layer.

## Setup and run

**App:** needs a Mac with Xcode 26 (the app targets iOS 26).

1. Open `HelloiPhone/HelloiPhone.xcodeproj` in Xcode.
2. Pick an iPhone simulator or a connected iPhone.
3. Press Run.

**iPhone Deployer (optional VS Code extension):** needs JDK 21, Node.js, Xcode command line tools and the `code` command for VS Code.

```
cd iphone-deployer
./build.sh
```

Then reload VS Code. The Deploy panel lists connected iPhones and simulators and builds, installs and launches the app.

## Project structure

```
HelloiPhone/HelloiPhone/
  HelloiPhoneApp.swift     app entry point
  ContentView.swift        tab bar: Home, Grades, Browse, You, Search
  OnboardingView.swift     role and school picker
  HomeView.swift           home screen for students or parents
  GradesView.swift         grades, course details, what-if calculator
  GradesStore.swift        loads grades and writes the summary
  HACClient.swift          Home Access Center sign-in and page parsing
  GradeModels.swift        courses, assignments, GPA, attendance
  Catalog.swift, Schools.swift   district resources and campuses
  AuthView.swift, AccountStore.swift   local accounts
iphone-deployer/
  java/src/                device discovery, build, install, launch
  extension.js, media/     VS Code panel
```

## Planned next

- Notifications when a new grade or missing assignment is posted.
- A home screen widget with current averages.
- Unit tests for the Home Access Center parser using saved sample pages.
- Show bus stop and route details inside the app instead of linking out.
- Rename the Xcode project folder from HelloiPhone to SchoolHub.
