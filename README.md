# MEYA'S AI Voice Assistant

A Flutter starter project for a bilingual Bengali/English voice assistant.

## Current milestone
- Flutter app shell and home screen
- Bengali/English language selection
- Speech-to-text and text-to-speech dependencies
- OpenAI API integration is intentionally not enabled until a secure backend is configured
- Wake-word ("Hey MEYA") always-on detection is a later Android-native milestone

## Important security
Never put an OpenAI API key in this app or commit it to GitHub. The app must call a backend that stores the key securely.

## Build prerequisites
This repository currently contains the Flutter source starter, not a complete generated Android project. A Flutter SDK environment must generate the Android wrapper before an APK can be built.

## Next milestones
1. Generate the Flutter Android project wrapper.
2. Connect speech recognition and text-to-speech.
3. Add a secure backend for OpenAI Responses API.
4. Add Android foreground microphone service and a wake-word engine for "Hey MEYA".
