import 'dart:ui';

/// UI text in English and Spanish, picked from the phone's language.
class Strings {
  const Strings._(this._es);

  factory Strings.of(Locale locale) => Strings._(locale.languageCode == 'es');

  final bool _es;
  String _t(String en, String es) => _es ? es : en;

  String get guide => _t('Guide', 'Guía');
  String get guideAsset => 'assets/guide/${_t('en', 'es')}.md';
  String get retry => _t('Try again', 'Reintentar');
  String get cancel => _t('Cancel', 'Cancelar');

  String get noRootTitle => _t('Custos needs root', 'Custos necesita root');
  String get noRootBody => _t(
    'Open Magisk, go to Superuser and turn Custos on. If it is not in the list, tap + to find it. Then try again.',
    'Abre Magisk, entra en Superusuario y activa Custos. Si no está en la lista, toca + para buscarlo. Después, reintenta.',
  );

  String get protected => _t('Protected', 'Protegido');
  String get protectedBody => _t(
    'Custos is watching USB, ADB and the panic buttons.',
    'Custos vigila el USB, ADB y los botones de pánico.',
  );
  String get alert => _t('Alert', 'Alerta');
  String get alertBody => _t(
    'Something unusual happened. Custos returns to normal by itself if nothing else does.',
    'Ha pasado algo inusual. Custos vuelve solo a la normalidad si no ocurre nada más.',
  );
  String get partial => _t('Not fully protected', 'Protección incompleta');
  String get partialBody => _t(
    'Some monitors are not running. Restart the phone. If this stays, open Custos again to check.',
    'Hay vigilantes parados. Reinicia el teléfono y abre Custos otra vez para comprobarlo.',
  );
  String get unreadableBody => _t(
    'Custos cannot read its own state. Update the engine if the app offers it, then restart the phone. '
        'Custos may come back in panic mode: your phrase ends it.',
    'Custos no puede leer su propio estado. Actualiza el motor si la app lo ofrece y reinicia el teléfono. '
        'Puede que Custos vuelva en modo pánico: tu frase lo termina.',
  );
  String get moduleFault => _t(
    'The installed module can stop its own ADB blocker. The engine in this app has the fix.',
    'El módulo instalado puede parar su propio bloqueo de ADB. El motor de esta app trae el arreglo.',
  );
  String get copyDiagnostics => _t('Copy diagnostics', 'Copiar diagnóstico');
  String get diagnosticsCopied => _t(
    'Copied. Paste it in the chat. It does not include your phrase.',
    'Copiado. Pégalo en el chat. No incluye tu frase.',
  );
  String get hostile => _t('Panic mode is on', 'Modo pánico activado');
  String get hostileBody => _t(
    'USB, ADB, radios and fingerprint are off. Enter your recovery phrase to go back to normal.',
    'USB, ADB, redes y huella están desactivados. Escribe tu frase de recuperación para volver a la normalidad.',
  );
  String get lockdown => _t('Permanently locked', 'Bloqueo permanente');
  String get lockdownBody => _t(
    'Too many wrong phrases. The recovery phrase was erased and the app can no longer undo panic mode.',
    'Demasiadas frases incorrectas. La frase de recuperación se ha borrado y la app ya no puede salir del modo pánico.',
  );
  String get notInstalled => _t('Not protected yet', 'Aún sin protección');
  String get notInstalledBody => _t(
    'Choose a recovery phrase to turn Custos on. It is the only way out of panic mode, so memorize it.',
    'Elige una frase de recuperación para activar Custos. Es la única forma de salir del modo pánico, así que memorízala.',
  );
  String get notInstalledReadyBody => _t(
    'You already have a recovery phrase on this phone. Turn Custos on to keep using it.',
    'Ya tienes una frase de recuperación en este teléfono. Activa Custos para seguir usándola.',
  );

  String get triggers => _t('Panic buttons', 'Botones de pánico');
  String get usb => _t('USB blocking', 'Bloqueo de USB');
  String get adb => _t('ADB blocking', 'Bloqueo de ADB');
  String get running => _t('Active', 'Activo');
  String get stopped => _t('Stopped', 'Parado');
  String get phraseRow => _t('Recovery phrase', 'Frase de recuperación');
  String get phraseOk => _t('Yours', 'Personal');
  String get phraseMissing => _t('Not set', 'Sin configurar');
  String get engineRow => _t('Engine', 'Motor');
  String get engineModule => _t('Magisk module', 'Módulo de Magisk');
  String get engineApp => _t('This app', 'Esta app');

  String get changePhrase => _t('Change phrase', 'Cambiar frase');
  String get choosePhrase => _t('Choose phrase', 'Elegir frase');
  String get phraseLabel => _t('Recovery phrase', 'Frase de recuperación');
  String get phraseAgain => _t('Repeat the phrase', 'Repite la frase');
  String get phraseShort =>
      _t('Use at least 8 characters.', 'Usa al menos 8 caracteres.');
  String get phraseBackslash => _t(
    r'The \ character is not allowed.',
    r'No se puede usar el carácter \.',
  );
  String get phraseMismatch =>
      _t('The phrases do not match.', 'Las frases no coinciden.');
  String get phraseSaved => _t('Phrase saved', 'Frase guardada');
  String get show => _t('Show', 'Mostrar');
  String get hide => _t('Hide', 'Ocultar');

  String get activate => _t('Turn on Custos', 'Activar Custos');
  String get activated => _t('Custos is on', 'Custos activado');
  String get panic => _t('Hold for panic mode', 'Mantén pulsado: modo pánico');
  String get panicBody => _t(
    'Locks the screen, cuts USB, ADB and radios, turns the fingerprint off and signs you out of apps. '
        'Only your recovery phrase undoes it.',
    'Bloquea la pantalla, corta USB, ADB y redes, desactiva la huella y cierra la sesión de tus apps. '
        'Solo tu frase de recuperación lo desactiva.',
  );
  String get panicTest => _t('Test panic mode', 'Probar el modo pánico');
  String get panicTestBody => _t(
    'This is the real thing, and it signs you out of apps. The difference: if you cannot leave with your '
        'phrase, it ends by itself after 5 minutes. Do not restart the phone during the test.',
    'Es el modo pánico real y cierra la sesión de tus apps. La diferencia: si no puedes salir con tu '
        'frase, termina solo a los 5 minutos. No reinicies el teléfono durante la prueba.',
  );
  String get panicNeedsPhrase => _t(
    'Choose your own recovery phrase first. Without it you could not leave panic mode.',
    'Elige antes tu propia frase de recuperación. Sin ella no podrías salir del modo pánico.',
  );

  String get recover => _t('Leave panic mode', 'Salir del modo pánico');
  String get recovered => _t('Back to normal', 'Todo vuelve a la normalidad');
  String attemptsLeft(int n) => n <= 1
      ? _t(
          'Last attempt. If you fail, the lock is permanent.',
          'Último intento. Si fallas, el bloqueo será permanente.',
        )
      : _t('$n attempts left', 'Quedan $n intentos');
  String lockedOut(int seconds) => _t(
    'Too many attempts. Wait ${_clock(seconds)}.',
    'Demasiados intentos. Espera ${_clock(seconds)}.',
  );

  String missedBoots(int n) => _t(
    'The phone started ${n == 1 ? 'once' : '$n times'} without Custos. '
        'That happens in safe mode, or if Magisk switches Custos off. If it was not you, someone may have tried to get around it.',
    'El teléfono arrancó ${n == 1 ? 'una vez' : '$n veces'} sin Custos. '
        'Pasa en modo seguro o si Magisk desactiva Custos. Si no fuiste tú, puede que alguien intentara esquivarlo.',
  );
  String get rebootPending => _t(
    'Restart the phone to finish the engine change.',
    'Reinicia el teléfono para terminar el cambio de motor.',
  );
  String get updateAvailable => _t(
    'This app brings a different engine version.',
    'Esta app trae otra versión del motor.',
  );
  String get update => _t('Update engine', 'Actualizar motor');
  String get updated => _t(
    'Engine updated. Restart the phone to use it.',
    'Motor actualizado. Reinicia el teléfono para usarlo.',
  );

  String get useAppEngine =>
      _t('Use the app engine', 'Usar el motor de la app');
  String get useAppEngineBody => _t(
    'The app starts Custos by itself and the Magisk module is disabled, not deleted. '
        'Your phrase and settings stay. You need to restart the phone.',
    'La app arrancará Custos por sí sola y el módulo de Magisk quedará desactivado, sin borrarse. '
        'Se conservan tu frase y tus ajustes. Hay que reiniciar el teléfono.',
  );
  String get useModule => _t('Go back to the module', 'Volver al módulo');
  String get useModuleBody => _t(
    'The Magisk module is enabled again and the app engine is removed. You need to restart the phone.',
    'Se reactiva el módulo de Magisk y se quita el motor de la app. Hay que reiniciar el teléfono.',
  );
  String get removeModule =>
      _t('Delete the Magisk module', 'Borrar el módulo de Magisk');
  String get removeModuleBody => _t(
    'The app already does everything the module did. Your phrase and settings stay. '
        'The module disappears when you restart the phone, and you can no longer go back to it from here.',
    'La app ya hace todo lo que hacía el módulo. Se conservan tu frase y tus ajustes. '
        'El módulo desaparece al reiniciar el teléfono y ya no podrás volver a él desde aquí.',
  );
  String get moduleRemoved => _t(
    'Restart the phone to finish deleting the module.',
    'Reinicia el teléfono para terminar de borrar el módulo.',
  );
  String get removeEngine => _t('Remove the engine', 'Quitar el motor');
  String get removeEngineBody => _t(
    'Custos stops protecting this phone. Do this before you uninstall the app: '
        'uninstalling alone leaves the engine running.',
    'Custos dejará de proteger este teléfono. Hazlo antes de desinstalar la app: '
        'si solo la desinstalas, el motor sigue funcionando.',
  );
  String get removed => _t(
    'Engine removed. Restart the phone to finish.',
    'Motor quitado. Reinicia el teléfono para terminar.',
  );

  String get settings => _t('Settings', 'Ajustes');
  String get volumeTrigger =>
      _t('Volume down 5 times', 'Bajar volumen 5 veces');
  String get volumeTriggerBody => _t(
    'Pressing it 5 times within 3 seconds starts panic mode.',
    'Pulsarlo 5 veces en 3 segundos activa el modo pánico.',
  );
  String get simTrigger => _t('SIM removed', 'Extraer la SIM');
  String get simTriggerBody => _t(
    'Taking the SIM out raises an alert. With USB connected, it starts panic mode.',
    'Sacar la SIM pone Custos en alerta. Con el USB conectado, activa el modo pánico.',
  );
  String get panicReboot =>
      _t('Restart on panic', 'Reiniciar al entrar en pánico');
  String get panicRebootBody => _t(
    'Panic mode also restarts the phone, so the keys to your data leave its memory. '
        'You then need your PIN to unlock it and your phrase to leave panic mode. It is so fast that apps may stay signed in. The panic test does not restart.',
    'El modo pánico también reinicia el teléfono, para que las claves de tus datos salgan de la memoria. '
        'Después necesitas tu PIN para desbloquearlo y tu frase para salir del modo pánico. Es tan rápido que puede quedar alguna sesión abierta en tus apps. La prueba no reinicia.',
  );
  String get pinSwitch => _t('PIN to open Custos', 'PIN para abrir Custos');
  String get pinSwitchBody => _t(
    'Custos asks for it every time you come back to the app. The panic button and your recovery phrase work without it.',
    'Custos lo pide cada vez que vuelves a la app. El botón de pánico y tu frase de recuperación funcionan sin él.',
  );
  String get pinAdvice => _t(
    'Use a different PIN from the one of your screen. If you forget it, your recovery phrase turns it off.',
    'Usa un PIN distinto al de la pantalla. Si lo olvidas, tu frase de recuperación lo quita.',
  );
  String get pinLabel => 'PIN';
  String get pinAgain => _t('Repeat the PIN', 'Repite el PIN');
  String get pinShort =>
      _t('Use at least 4 digits.', 'Usa al menos 4 números.');
  String get pinMismatch =>
      _t('The PINs do not match.', 'Los PIN no coinciden.');
  String get pinSave => _t('Save PIN', 'Guardar PIN');
  String get pinSaved => _t('PIN saved', 'PIN guardado');
  String get locked => _t('Custos is locked', 'Custos está cerrado');
  String get lockedBody => _t(
    'Enter the PIN of this app. It is not the one of your screen.',
    'Escribe el PIN de esta app. No es el de la pantalla.',
  );
  String get open => _t('Open', 'Abrir');
  String get pinForgot => _t('I forgot the PIN', 'He olvidado el PIN');
  String get pinForgotBody => _t(
    'Your recovery phrase turns the PIN off. You can choose another one in Settings. A mistake here only makes you wait.',
    'Tu frase de recuperación quita el PIN. Después puedes elegir otro en Ajustes. Si te equivocas aquí, solo tienes que esperar.',
  );
  String get pinBack => _t('Enter the PIN', 'Escribir el PIN');
  String get pinRemove => _t('Turn the PIN off', 'Quitar el PIN');
  String get pinRemoved => _t('The PIN is off', 'PIN quitado');

  String get newVersions =>
      _t('Look for a new version', 'Buscar una versión nueva');
  String get newVersionsBody => _t(
    'Custos has no internet access, so it cannot check by itself. This opens its download page in your browser, '
        'and the visit stays in the browser history.',
    'Custos no tiene acceso a internet y no puede comprobarlo solo. Se abrirá su página de descargas en tu navegador, '
        'y la visita quedará en el historial.',
  );
  String get noBrowser =>
      _t('No browser found', 'No se encuentra ningún navegador');
  String get tourMenu => _t('Repeat the tutorial', 'Repetir el tutorial');
  String get tourSkip => _t('Skip', 'Saltar');
  String get tourBack => _t('Back', 'Atrás');
  String get tourNext => _t('Next', 'Siguiente');
  String get tourFinish => _t('Got it', 'Entendido');
  String tourStep(int n, int total) =>
      _t('Tutorial · $n of $total', 'Tutorial · $n de $total');

  String get tourWelcome => _t('What Custos does', 'Qué hace Custos');
  String get tourWelcomeUsb => _t(
    'It blocks data over the USB cable, so a computer cannot copy what is on your phone.',
    'Bloquea los datos por el cable USB, para que un ordenador no pueda copiar lo que hay en tu teléfono.',
  );
  String get tourWelcomeCharge => _t(
    'Charging still works. If you want to move files by cable, you would have to remove the engine first.',
    'Cargar sigue funcionando. Si quieres pasar archivos por cable, antes tendrías que quitar el motor.',
  );
  String get tourWelcomePanic => _t(
    'If someone is about to take your phone, panic mode closes it down in seconds.',
    'Si alguien va a quitarte el teléfono, el modo pánico lo cierra en segundos.',
  );

  String get tourPanic => _t('Panic mode', 'El modo pánico');
  String get tourPanicButton => _t(
    'In the app: hold the red button until it fills up. A short tap does nothing.',
    'En la app: mantén pulsado el botón rojo hasta que se llene. Un toque corto no hace nada.',
  );
  String get tourPanicVolume => _t(
    'Without opening the app: press volume down 5 times within 3 seconds.',
    'Sin abrir la app: pulsa bajar volumen 5 veces en 3 segundos.',
  );
  String get tourPanicEffect => _t(
    'The screen locks, the fingerprint stops working, apps are signed out, and there are no calls or internet.',
    'La pantalla se bloquea, la huella deja de funcionar, se cierra la sesión de las apps y no hay llamadas ni internet.',
  );
  String get tourPanicWarning => _t(
    'Once Custos is on, the volume shortcut is always real. Do not try it out for fun.',
    'Con Custos activado, el atajo del volumen siempre va en serio. No lo pulses para probar.',
  );

  String get tourPhrase =>
      _t('Your recovery phrase', 'Tu frase de recuperación');
  String get tourPhraseMemorize => _t(
    'You choose it. It is what takes your phone out of panic mode, so pick one you will not forget under stress.',
    'La eliges tú. Es lo que saca al teléfono del modo pánico, así que usa una que no olvides con nervios.',
  );
  String get tourPhraseSecret => _t(
    'Do not reuse your screen PIN, and do not keep the phrase on this phone.',
    'No repitas el PIN de la pantalla ni guardes la frase en este teléfono.',
  );
  String get tourPhraseForgot => _t(
    'If you forget it, do not guess. Leave the phone on: panic mode ends by itself after 72 hours.',
    'Si la olvidas, no pruebes a adivinar. Deja el teléfono encendido: el modo pánico termina solo a las 72 horas.',
  );
  String get tourPhraseWarning => _t(
    'The third wrong phrase locks the phone in panic mode for good. Nobody can undo it from the app.',
    'La tercera frase incorrecta deja el teléfono en modo pánico para siempre. Nadie puede deshacerlo desde la app.',
  );

  /// Not a phrase anyone should use for real. Same in both languages.
  static const practicePhrase = 'custos 123';
  String get tourTry => _t('Try it safely', 'Pruébalo sin riesgo');
  String get tourTrySafe => _t(
    'This is a rehearsal. Nothing on this page changes your phone.',
    'Esto es un ensayo. Nada de esta página cambia tu teléfono.',
  );
  String get tourTryButton =>
      _t('Practice: hold here', 'Ensayo: mantén pulsado');
  String get tourTryHint => _t(
    'Keep your finger on the button until it fills up. Do not use the volume buttons here.',
    'Deja el dedo en el botón hasta que se llene. Aquí no uses los botones de volumen.',
  );
  String get tourTryPanic =>
      _t('This would be panic mode', 'Esto sería el modo pánico');
  String get tourTryPanicBody => _t(
    'Still a rehearsal. For real, the screen would lock now. You would unlock it with your PIN and open Custos to see this.',
    'Sigue siendo un ensayo. De verdad, ahora se bloquearía la pantalla. La desbloquearías con tu PIN y abrirías Custos para ver esto.',
  );
  String tourTryPhrase(String phrase) => _t(
    'To leave, type this practice phrase: $phrase',
    'Para salir, escribe esta frase de ensayo: $phrase',
  );
  String get tourTryWrong => _t(
    'That is not it. Here you can try as often as you want. For real, the third mistake is permanent.',
    'No es esa. Aquí puedes probar las veces que quieras. De verdad, el tercer fallo es definitivo.',
  );
  String get tourTryDone => _t('That is all there is to it', 'Eso es todo');
  String get tourTryDoneBody => _t(
    'You entered and left panic mode. For real, you use your own phrase instead of the practice one.',
    'Has entrado y salido del modo pánico. De verdad, usarás tu propia frase en lugar de la de ensayo.',
  );
  String get tourTryAgain => _t('Practice again', 'Repetir el ensayo');

  String get tourStart => _t('Getting started', 'Para empezar');
  String get tourStartRoot => _t(
    'Open Magisk, go to Superuser, tap + and turn Custos on. If Magisk asks you first, tap Grant.',
    'Abre Magisk, entra en Superusuario, toca + y activa Custos. Si Magisk te pregunta antes, toca Conceder.',
  );
  String get tourStartPhrase => _t(
    'If you have no recovery phrase yet, choose it on the next screen and tap "Turn on Custos".',
    'Si aún no tienes frase de recuperación, elígela en la siguiente pantalla y toca "Activar Custos".',
  );
  String get tourStartCheck => _t(
    'A green shield and "Protected" mean that all is well. Check it after restarting the phone and before you travel.',
    'Un escudo verde y "Protegido" indican que todo va bien. Compruébalo al reiniciar el teléfono y antes de viajar.',
  );
  String get tourStartMenu => _t(
    'The three-dot menu lets you repeat this tutorial. Before uninstalling the app, use "Remove the engine" there.',
    'En el menú de tres puntos puedes repetir este tutorial. Antes de desinstalar la app, usa ahí "Quitar el motor".',
  );

  String error(String code) => switch (code) {
    'invalid_phrase' => _t('Wrong phrase', 'Frase incorrecta'),
    'wrong_pin' => _t('Wrong PIN', 'PIN incorrecto'),
    'locked_out' || 'pin_wait' => _t(
      'Too many attempts. Wait a few minutes.',
      'Demasiados intentos. Espera unos minutos.',
    ),
    'lockdown' => lockdown,
    'no_busybox' => _t(
      'Magisk BusyBox was not found.',
      'No se encuentra el BusyBox de Magisk.',
    ),
    'hostile_active' => _t(
      'Leave panic mode first.',
      'Sal antes del modo pánico.',
    ),
    'engine_outdated' => _t(
      'Update the engine first.',
      'Actualiza antes el motor.',
    ),
    'phrase_required' => panicNeedsPhrase,
    'no_root' => noRootTitle,
    _ => _t('Something failed ($code)', 'Algo ha fallado ($code)'),
  };

  static String _clock(int s) =>
      '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}
