@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_to_text_web.dart';
import 'package:speech_to_text_platform_interface/speech_to_text_platform_interface.dart';
import 'package:web/web.dart' as web;

void main() {
  test('web Hindi mode sets fixed hi-IN, then restores default language',
      () async {
    final recognition = web.window
        .getProperty<JSObject>('webkitSpeechRecognition'.toJS)
        .getProperty<JSObject>('prototype'.toJS);
    final originalStart = recognition.getProperty<JSAny?>('start'.toJS);
    final originalAbort = recognition.getProperty<JSAny?>('abort'.toJS);
    String? language;
    // A JS function captures its receiver without starting the microphone.
    final capture = ((JSObject self) {
      language = self.getProperty<JSString>('lang'.toJS).toDart;
    }).toJSCaptureThis;
    recognition.setProperty('start'.toJS, capture);
    recognition.setProperty('abort'.toJS, (() {}).toJS);
    addTearDown(() {
      recognition.setProperty('start'.toJS, originalStart);
      recognition.setProperty('abort'.toJS, originalAbort);
    });

    final plugin = SpeechToTextPlugin();
    expect(await plugin.initialize(), isTrue);
    expect(await plugin.listen(options: SpeechListenOptions(
      hindiRecognitionMode: HindiRecognitionMode.hindiEnglishAutoSwitch,
    )), isTrue);
    expect(language, 'hi-IN');
    await plugin.cancel();
    expect(await plugin.listen(), isTrue);
    expect(language, web.window.navigator.language);
    await plugin.cancel();
  });

  test(
    'supplied track preferences, silence, cancellation and denial',
    () async {
      final devices = web.window.navigator.mediaDevices;
      final recognition = web.window
          .getProperty<JSObject>('webkitSpeechRecognition'.toJS)
          .getProperty<JSObject>('prototype'.toJS);
      void replace(JSObject target, String key, JSFunction callback) {
        final original = target.getProperty<JSAny?>(key.toJS);
        addTearDown(() => target.setProperty(key.toJS, original));
        target.setProperty(key.toJS, callback);
      }

      var starts = 0;
      var stops = 0;
      var settings = 0;
      final track = JSObject()
        ..setProperty('readyState'.toJS, 'live'.toJS)
        ..setProperty('muted'.toJS, true.toJS)
        ..setProperty(
          'stop'.toJS,
          (() {
            stops++;
          }).toJS,
        )
        ..setProperty(
          'getSettings'.toJS,
          (() {
            settings++;
            return {'noiseSuppression': false}.jsify();
          }).toJS,
        );
      final stream = JSObject()
        ..setProperty('getTracks'.toJS, (() => [track].toJS).toJS)
        ..setProperty('getAudioTracks'.toJS, (() => [track].toJS).toJS);
      replace(
        recognition,
        'start',
        ((JSObject audio) {
          starts++;
        }).toJS,
      );
      replace(recognition, 'stop', (() {}).toJS);
      replace(recognition, 'abort', (() {}).toJS);
      replace(
        devices,
        'getSupportedConstraints',
        (() => {'noiseSuppression': true}.jsify()).toJS,
      );
      Object? audio;
      var response = Completer<JSObject>();
      replace(
        devices,
        'getUserMedia',
        ((JSObject constraints) {
          audio = constraints.getProperty<JSAny>('audio'.toJS).dartify();
          return response.future.toJS;
        }).toJS,
      );

      final plugin = SpeechToTextPlugin();
      expect(await plugin.initialize(), isTrue);
      final baseline = SpeechListenOptions(webAudioSource: true);
      final enhanced = baseline.copyWith(
        noiseSuppression: true,
        echoCancellation: true,
      );
      response.complete(stream);
      expect(await plugin.listen(options: baseline), isTrue);
      expect(audio, true);
      expect(settings, 0);
      await plugin.stop();
      expect(await plugin.listen(options: enhanced), isTrue);
      expect(audio, {'noiseSuppression': true});
      expect(settings, 1);
      await plugin.cancel();
      expect(stops, 2);
      response = Completer<JSObject>();
      final pending = plugin.listen(options: enhanced);
      await plugin.cancel();
      response.complete(stream);
      expect(await pending, isFalse);
      expect(stops, 3);
      response = Completer<JSObject>();
      final denied = plugin.listen(options: enhanced);
      response.completeError(StateError('permission denied'));
      expect(await denied, isFalse);
      expect(starts, 2);
    },
  );
}
