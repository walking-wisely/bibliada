# Checking VoiceOver

Untested: the first run confirms each step and corrects this page.

All of it happens in the VM. Turn on "Allow VoiceOver to be controlled with AppleScript" in
VoiceOver Utility there, never on the owner's machine.

## What it says

Move the VoiceOver cursor along the scenario and read each phrase:

```
osascript -e 'tell application "VoiceOver" to get content of last phrase'
```

Keep the phrases in order. Judge them as a person who cannot see the screen: is each control
named, its role and state given, the order sensible, anything announced twice or not at all?

## How it sounds

Run for each language the app offers, since a voice for one language reading another is not
visible in the phrase text.

1. Route the VM's audio through a loopback device and record it with `ffmpeg`.
2. Transcribe the recording locally with `whisper.cpp`.
3. Compare the transcript with the phrases. A difference is a lead, not a finding: replay that
   part before recording it, since the transcriber errs too.

Install the loopback device and `whisper.cpp` on first use.
