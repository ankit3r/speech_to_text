# Supplied microphone experiment

Use this checkout for **both** packages. In the consuming app's pubspec, point
speech_to_text at the checkout's speech_to_text directory and add a
dependency_overrides path to the sibling speech_to_text_platform_interface.
The published interface lacks these flags. Keep the override local.

After initialize and an explicit user listen action, try Android 13+ with an
installed on-device language model.

```dart
await speech.listen(
  onResult: showTranscript,
  listenOptions: SpeechListenOptions(
    androidAudioSource: true,
    onDevice: true,
    noiseSuppression: true,
    echoCancellation: true,
    pauseFor: const Duration(seconds: 8),
  ),
);
```

For existing secure desktop Chromium 150+ supplied capture, replace
androidAudioSource and onDevice with webAudioSource: true. Browser recognition
may send audio off-device. Skip Web if that is unacceptable. No new recognition
service, audio storage, microphone permission or background capture is added.
Effects alone never opt into supplied capture. Both default to false, leaving
platform defaults intact. The OS or browser may already process the baseline.

* [Android NS](https://developer.android.com/reference/android/media/audiofx/NoiseSuppressor)
  targets background noise. [AEC](https://developer.android.com/reference/android/media/audiofx/AcousticEchoCanceler)
  targets playback leaking into the mic. Session control, playback reference,
  route and vendor implementation vary. Either effect can fail independently.
  Keep VOICE_RECOGNITION and the existing mono PCM stream and segmentation.
* [Media Capture and Streams](https://www.w3.org/TR/mediacapture-streams/)
  distinguishes recognized constraints from settings. Plain true preferences
  can be ignored. Check debugLogging in a synthetic session for requested Android
  effect states or browser preferences and reported track settings. Unknown or
  false is no confirmation. Denied capture never triggers a second mic request.
* Neither effect reliably separates a competing speaker, authenticates anyone,
  interprets orders or authorizes actions. Require app confirmation. Avoid a
  threshold VAD that drops first syllables, quiet words or pauses. No frames
  are gated by this patch.

## Reproduce

Use Flutter 3.44.0, Kotlin 2.1.21 and Chromium 150+. From a fresh checkout
run the following in a shell with CHROME_EXECUTABLE set if needed.

```sh
cd speech_to_text_platform_interface
flutter pub get && flutter test && flutter analyze lib test
cd ../speech_to_text
printf 'dependency_overrides:\n  speech_to_text_platform_interface:\n    path: ../speech_to_text_platform_interface\n' > pubspec_overrides.yaml
sed 's|path: ../|path: ../../|' pubspec_overrides.yaml > example/pubspec_overrides.yaml
flutter pub get && flutter test && flutter analyze lib test
flutter test --platform chrome test/capture_web_test.dart
(cd example && flutter build web --no-wasm-dry-run)
(cd android && kotlinc $(find src -name 'CaptureEffects*.kt') -include-runtime -d /tmp/effects.jar && java -jar /tmp/effects.jar)
```

## Raja's paired room test

Use a private room with no bystanders. Play original local synthetic speech or
consented clips, never ambient recordings of customers. Persist no mic audio.
Disable order actions. Save only synthetic reference IDs, counts and timings.
Record OS, model, route, recognizer, locale, browser, requested and confirmed
effects, volume and distance. Keep the phone fixed 40 cm from target playback
and noise at 90 degrees one metre away. Calibrate separately at the mic with
an SPL meter. Target 65 dBA then quiet 55 dBA. Test quiet room, synthetic fan
at 55 dBA and unrelated synthetic conversation at 65 dBA separately.

Use every quantity (one, two, three), item (tea, coffee) and modifier (with
milk, without milk) in “two tea without milk” form. Use the same 12 clips in
each condition, three repeats. Rotate arm order each repeat. Include local
speaker TTS “please confirm two tea” at fixed 60% volume before and overlapping
the target by 500 ms. Test no TTS separately.

| Arm | Requested effects | App behavior |
|---|---|---|
| A | none | existing interruptions |
| B | NS | existing interruptions |
| C | NS + AEC | existing interruptions |
| D | NS | explicit half-duplex TTS gate |
| E | NS + AEC | same gate |

D and E are separate host-app experiments. Opt in explicitly. Before TTS,
block new listens and cancel the current turn (or stop and drain its final
result if wanted). Wait for capture shutdown, discard stale callbacks by turn
ID and play only after shutdown. On completion, failure or interruption clear
the block, then require a fresh explicit listen. Never auto-restart. Count
speech during the block as missed barge-in. Keep the normal app unchanged.
This gate only addresses self-playback. Compare B/D and C/E separately.

* Lowercase, strip punctuation, normalize digits to words. Pool word edit
  distance divided by reference words for WER. Score exact quantity, item and
  modifier matches separately and all three together per trial. Count missing
  results as deletions and misses. Include blocked trials.
* Count missing first and last words per trial, and p50/p95 milliseconds from
  target onset to first partial and target end to final using a shared monotonic
  playback/event clock. Report timeouts separately. These are word clipping
  proxies, not waveform measurements.
* Run ten minutes each of silence/muted mic, conversation only and TTS only.
  Count nonempty finals and apparent orders per elapsed minute and per active
  listen minute. Report active time and blocked time. Never interpret these
  as proof of speaker identity.
* Repeat a two-minute sequence with 0.5, 3 and 9 second gaps and an 8 second
  pause setting. Compare segment order, early ends and duplicate words with A.
  Explicitly start each new session. Deny permission, mute/unmute, unplug the
  headset, cancel while opening and during speech, stop twice and simulate
  recognition failure. Check mic indicator clears, no late result is used and
  a fresh listen works. Test on at least two Android vendors and desktop.
* Report per-device paired deltas against A, including unchanged settings.
  Reject regressions in quiet entity accuracy, clipping or unintended capture.
  Do not infer improved recognition from effect flags or mock tests.


## Native Hindi recognition and optional language switching

The personal-use branch combines the existing capture effects experiment with
an opt-in recognition-language preference. Nothing changes for apps that leave
the option disabled.

```dart
await speech.listen(
  listenOptions: SpeechListenOptions(
    hindiRecognitionMode: HindiRecognitionMode.hindiEnglishAutoSwitch,
    // Enable these only if you explicitly want offline supplied-mic capture:
    androidAudioSource: true,
    onDevice: true,
    noiseSuppression: true,
    echoCancellation: true,
  ),
  onResult: (result) {
    print(result.recognizedWords);
  },
);
```

* Use `HindiRecognitionMode.nativeHindi` for fixed Hindi. It requests the
  `hi-IN` recognizer, which normally returns Devanagari, rather than a
  Roman-Hindi locale. `hindiEnglishAutoSwitch` requests Android 14/API 34+
  balanced automatic switching only between `hi-IN` and `en-IN`.
* API 33 and older, iOS, and browsers use fixed Hindi; they do not get
  automatic switching from this option. Existing explicit English and
  `hi-Latn-IN` locale selections are left intact. Other platforms follow
  their existing locale support.
* Android speech recognizer implementations may ignore language switching.
  Both language models must be installed/available; the engine can report
  an error if switching fails. No model is downloaded or network recognition
  silently enabled by this feature.
* Script and code-switch quality depend on the installed recognizer and its
  language models. The package requests native Hindi but does not translate,
  guess a script, or mutate partial/final recognition output. A device test
  must verify actual Devanagari/English text; do not treat a flag or successful
  compile as proof of recognition quality.

Android API behavior:
https://developer.android.com/reference/android/speech/RecognizerIntent#EXTRA_ENABLE_LANGUAGE_SWITCH

Manual verification (not a recording of existing private speech):
1. Android 14+ with Hindi and English recognition models available, choose
   nativeHindi, say "आज खाना तैयार है", and inspect the exact returned text.
2. Choose hindiEnglishAutoSwitch; say Hindi, English, and a mixed phrase,
   check actual output and completion timing; compare fixed Hindi.
3. Stop, switch explicitly to English or hi-Latn-IN if available, then disable
   the option; confirm no leaked language-switch request.
4. Repeat with noise suppression/echo cancellation opt-in and baseline;
   compare a clean script, fan/babble noise, and long pauses. This does not
   imply that background speakers can be perfectly isolated.
