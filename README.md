# Symptom Log

Private iPhone app for logging symptoms, blood pressure, and medication doses. Distributed only through TestFlight.

## Features

- **Numbness**: mark areas on a front/back body map (tap or drag), then answer questions for each area: sensation type, strength, pattern, where it started. Add time, duration, trigger, other symptoms, notes. A heat map shows where episodes happen.
- **Blood pressure**: log a reading at any time, with position, heart rate, and a note.
- **Cycle**: daily diary with flow, pads/tampons used, pain, symptoms, mood. A calendar shows period days, symptom days, and numbness days. The app computes cycle day and average cycle length.
- **Report**: PDF and CSV for 30 days, 90 days, 6 months, or all, with the sections you choose. The PDF includes the body heat map and the symptoms in the 7 days before each period.
- Data syncs to the user's private iCloud (SwiftData + CloudKit).

Debug builds accept `-seedDemo YES`, `-tab N`, and `-openEpisode YES` as launch arguments for sample data.

## Build

The Xcode project is generated from `project.yml`:

```
brew install xcodegen   # once
xcodegen generate
open SymptomLog.xcodeproj
```

Bundle ID `io.bcconsulting.symptomlog`, iCloud container `iCloud.io.bcconsulting.symptomlog`.

## Release to TestFlight

1. In Xcode, select the SymptomLog target > Signing & Capabilities. Confirm the team and that the iCloud container is checked.
2. In App Store Connect, create an app with bundle ID `io.bcconsulting.symptomlog`.
3. Increase `CURRENT_PROJECT_VERSION` in `project.yml`, run `xcodegen generate`.
4. Product > Archive, then Distribute App > TestFlight Internal Only.
5. In App Store Connect > TestFlight, add testers to an internal group.

Before the first TestFlight build, deploy the CloudKit schema to Production: run a debug build on a device, add 1 of each entry type, then CloudKit Console > Schema > Deploy Schema Changes. TestFlight builds use the Production CloudKit environment.
