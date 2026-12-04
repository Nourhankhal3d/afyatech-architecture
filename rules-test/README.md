# Firestore rules tests

These tests load `../firestore.rules` into the Firebase Firestore Emulator and check both
allowed and denied operations for each role. They use the demo project id `demo-afyatech`:
no real Firebase project, key or service account is needed or used.

Requirements: Node 18+, Java 11+ (the emulator), and network access to install the packages once.

```
cd rules-test
npm install
npm test
```

Status: written without access to the emulator. They have not been run yet; do not treat the
rules as verified until `npm test` passes.
