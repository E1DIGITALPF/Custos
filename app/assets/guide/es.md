# Qué hace Custos
> La idea en un minuto

Custos dificulta que alguien copie los datos de tu teléfono por el puerto USB y te da un modo pánico para cuando estén a punto de quitártelo.

Mientras Custos está activo, hace dos cosas todo el tiempo:

- Bloquea los datos por USB. El teléfono solo carga.
- Bloquea ADB, el canal de depuración de Android que suelen usar las herramientas de extracción de datos.

Cuando activas el modo pánico, además bloquea la pantalla, apaga las redes, desactiva la huella y cierra la sesión de tus apps. Solo tu frase de recuperación devuelve el teléfono a la normalidad.

Custos necesita un teléfono con root. Funciona por sí solo: no hace falta instalar el antiguo módulo de Magisk.

**Importante:** Custos es un prototipo. Se ha probado en un solo teléfono real, con Android 13 y Magisk, y en teléfonos simulados con Android 13 a 17. En otros teléfonos y versiones puede comportarse de otra forma, así que pruébalo en el tuyo antes de confiar en él.

# Primeros pasos
> Activar Custos por primera vez

1. Abre Custos. La primera vez muestra un tutorial corto que puedes saltarte. Después dale acceso root: abre Magisk, entra en Superusuario, toca **+** y activa Custos. Las versiones de Magisk anteriores a la 31.1 te lo preguntan: concédelo sin límite de tiempo.
2. Elige una frase de recuperación y escríbela dos veces. Necesita al menos 8 caracteres. Cuanto más larga, mejor.
3. Toca **Activar Custos**.
4. Reinicia el teléfono y vuelve a abrir Custos. Debe decir **Protegido**, con los tres vigilantes en **Activo**.
5. Pruébalo en casa antes de necesitarlo: abre el menú ⋮ y elige **Probar el modo pánico**.

Antes de la prueba, haz una copia de lo que no puedas perder. El modo pánico borra archivos de inicio de sesión de tus apps. El tema **El modo pánico** lo explica.

Desde ese momento, Custos arranca con el teléfono. No hace falta tener la app abierta.

# La pantalla principal
> Qué significa cada palabra y cada color

- **Protegido**: todo está funcionando.
- **Alerta**: ha pasado algo inusual, como que se ha sacado la SIM. Vuelve sola a la normalidad en unos 30 segundos.
- **Protección incompleta**: hay al menos un vigilante parado. Reinicia el teléfono y compruébalo otra vez.
- **Modo pánico activado**: el teléfono está cerrado hasta que escribas tu frase.
- **Bloqueo permanente**: hubo demasiadas frases incorrectas. Mira **Salir del modo pánico**.
- **Aún sin protección**: Custos está instalado, pero no activado.

## Las filas de abajo

- **Botones de pánico**: vigila los botones de volumen y de encendido.
- **Bloqueo de USB**: mantiene el puerto USB solo para cargar.
- **Bloqueo de ADB**: cierra la depuración de Android cada vez que se abre.
- **Frase de recuperación**: dice **Personal** cuando ya has elegido la tuya.
- **Motor**: la parte de Custos que hace el trabajo, y su versión. Lo normal es **Esta app**. **Módulo de Magisk** significa que el trabajo lo hace el módulo antiguo.

# El modo pánico
> Cómo activarlo y qué hace

Puedes activarlo de dos formas:

- Pulsa bajar volumen 5 veces en 3 segundos. No hace falta abrir la app.
- Mantén pulsado el botón rojo de la app algo más de un segundo. Un toque corto no hace nada.

El teléfono vibra tres veces cuando termina.

## Qué hace

- Bloquea la pantalla.
- Bloquea los datos por USB y ADB, y lo comprueba cada segundo.
- Activa el modo avión, y lo vuelve a activar si alguien lo quita. No es inmediato: en un teléfono tardó entre 4 y 25 segundos.
- Bloquea el modo seguro de Android, y hace que el propio Android rechace la transferencia de archivos por USB y la depuración.
- Impide desinstalar apps, para que nadie te quite la pantalla donde escribes tu frase. Vale para todas tus apps, no solo Custos, hasta que termine el modo pánico.
- Desactiva el ajuste de la huella. Tu PIN, patrón o contraseña sigue desbloqueando el teléfono.
- Cierra la sesión de tus apps y borra el portapapeles, las notificaciones y las palabras que ha aprendido tu teclado.

El modo pánico sobrevive a un reinicio. Apagar y encender el teléfono no lo termina. Con **Reiniciar al entrar en pánico** encendido en **Ajustes**, el teléfono además se reinicia en cuanto empieza el modo pánico.

## Qué puedes perder

Para cerrar tus sesiones, Custos borra archivos dentro de tus apps cuyo nombre parece de inicio de sesión, por ejemplo los que contienen "token", "session" o "auth". No toca tus fotos, vídeos ni documentos. Pero una app puede perder sus ajustes, o datos que guardaba en uno de esos archivos, y puede que no se cierre la sesión en todas. Ten una copia de lo importante.

## Evita accidentes

Bajar el volumen muy rápido con el botón puede activar el modo pánico. Si te pasa, escribe tu frase en la app.

# Salir del modo pánico
> Con tu frase, o esperando

1. Desbloquea el teléfono con tu PIN, patrón o contraseña.
2. Abre Custos.
3. Escribe tu frase de recuperación y toca **Salir del modo pánico**.

Después de cada desbloqueo tienes unos 2 minutos antes de que la pantalla se vuelva a bloquear. Si no te da tiempo, desbloquea y sigue.

## Tienes tres intentos

La tercera frase incorrecta es definitiva. Custos borra la frase y la app ya no puede salir del modo pánico. La app muestra cuántos intentos te quedan. Si dudas, para y espera.

## Si olvidaste la frase

El modo pánico termina solo a las 72 horas, con el teléfono encendido. **Cada reinicio empieza las 72 horas de nuevo**, así que déjalo cargando y no lo reinicies.

Esto solo funciona mientras te queden intentos. Después de la tercera frase incorrecta no hay salida automática.

## Si dice "Bloqueo permanente"

Tus archivos siguen ahí. Necesitas una app de terminal con root, como Termux:

1. Reinicia el teléfono y desbloquéalo con tu PIN.
2. Ejecuta esta orden en la terminal:

    su -c 'rm -rf /data/adb/custos/state.db /data/adb/custos/.panic /data/adb/custos/.recovery_failures /data/adb/custos/.recovery_lockout'

3. Reinicia el teléfono, abre Custos y elige una frase nueva.
4. Quita el modo avión y vuelve a activar la huella en los ajustes de Android.

# La frase de recuperación
> Cómo elegirla y cuidarla

No es tu PIN. El PIN desbloquea la pantalla. La frase saca a Custos del modo pánico.

- Elige varias palabras que puedas recordar bajo presión.
- No repitas tu PIN ni otra contraseña.
- Las mayúsculas, los espacios y las tildes cuentan.
- No se puede usar el carácter \.
- No la guardes en este teléfono. Una copia escrita en un lugar seguro, lejos del teléfono, puede salvarte.

Custos no guarda la frase, solo una huella matemática de ella (un hash SHA-512). Nadie puede recuperarla por ti. Alguien con root en tu teléfono podría copiar ese hash e intentar adivinar la frase, así que una frase corta es débil.

Para cambiarla, toca **Cambiar frase** en la pantalla principal. No se puede cambiar durante el modo pánico.

# El PIN de la app
> Para que nadie toque tus ajustes

Es opcional y viene apagado. Enciéndelo en **Ajustes**, con **PIN para abrir Custos**. Necesita al menos 4 números. Para cambiarlo, apágalo y enciéndelo otra vez.

Custos lo pide al abrir la app y cada vez que vuelves a ella. Frena a quien coja tu teléfono desbloqueado y quiera cambiar los ajustes o quitar el motor.

- **En una emergencia no estorba.** El botón rojo y el atajo del volumen funcionan sin el PIN. Para salir del modo pánico solo hace falta tu frase.
- **Usa un PIN distinto al de la pantalla.** Si alguien lo descubre, que no le sirva para desbloquear el teléfono.
- **Fallar no bloquea ni borra nada.** Al tercer fallo hay que esperar 30 segundos, y después cada vez más, hasta 15 minutos.

## Si lo olvidas

Toca **He olvidado el PIN** y escribe tu frase de recuperación. Los fallos aquí no cuentan para el bloqueo permanente. Después puedes elegir otro PIN en **Ajustes**.

## Lo que no hace

No oculta que Custos está instalado. Tampoco detiene a quien sepa usar el root, porque puede anular Custos sin abrir la app.

# Qué hace saltar a Custos
> Botones, SIM, USB y arranque

## Activa el modo pánico

- Bajar volumen 5 veces en 3 segundos, si no lo has apagado en **Ajustes**.
- El botón rojo de la app.
- Se saca la SIM y el teléfono recibe corriente por un cable USB, o la recibe mientras dura la alerta.
- El teléfono arranca de una forma que apunta a una manipulación: modo recovery o EDL, un arranque verificado fallido, o archivos que dejan las herramientas de extracción.

## Activa una alerta

- Se saca la SIM, si no lo has apagado en **Ajustes**.
- Se pulsa el botón de encendido 7 veces en 5 segundos. En muchos teléfonos, pulsarlo 5 veces llama a emergencias.
- Se cambia el modo avión 3 veces en 5 segundos.
- Ha cambiado algo pequeño en el arranque, por ejemplo tras una actualización del sistema.

Una alerta solo hace vibrar el teléfono y vigilar más de cerca. Termina en unos 30 segundos.

## No cuentes con esto

- **Los PIN incorrectos.** Hay una comprobación de 5 intentos fallidos, pero depende de un mensaje que muchos teléfonos no escriben, y se le puede escapar. No confíes en ella.
- **Un cable con la pantalla apagada.** No pasa nada. Los datos por USB ya están bloqueados.

# USB y depuración
> Por qué el ordenador ya no ve tu teléfono

Mientras Custos está activo, el USB solo sirve para cargar, siempre y no solo en modo pánico. Eso significa:

- No puedes copiar archivos a un ordenador por cable.
- No hay conexión compartida por USB, ni Android Auto por cable, ni ADB.
- En algunos teléfonos también pueden dejar de funcionar auriculares, teclados y memorias USB.
- Custos apaga las opciones de desarrollador y olvida los ordenadores que habías autorizado para depurar.

Para copiar archivos, usa el wifi o una tarjeta de memoria. Si necesitas el cable, elige **Quitar el motor** en el menú ⋮, reinicia y vuelve a activar Custos cuando acabes. Mientras tanto no tendrás protección.

En la mayoría de los teléfonos, el propio Android puede intentar abrir el puerto otra vez durante un momento. Custos lo revisa cada par de segundos y lo cierra. Salir del modo pánico tampoco lo abre.

# Antes de un control
> Fronteras, controles policiales y otros momentos de riesgo

1. **Apaga el teléfono antes de llegar.** Es la medida más fuerte. Hasta que escribas tu PIN después de encenderlo, la mayoría de tus datos siguen cifrados y la clave no está en la memoria.
2. Usa un PIN largo o una contraseña, no un patrón.
3. Lleva menos cosas. Lo que no está en el teléfono no te lo pueden sacar.
4. Haz una copia de seguridad y déjala en casa.
5. Comprueba el día antes que Custos dice **Protegido**.
6. Apréndete la frase de memoria e infórmate de tus derechos en ese país.

Si el teléfono está encendido y están a punto de quitártelo, pulsa bajar volumen 5 veces.

## Piénsalo antes

- El modo pánico se nota. Quien tenga el teléfono verá un teléfono bloqueado en modo avión, y los iconos de Custos y Magisk si pasa del bloqueo. Con Magisk 31.1 o posterior puedes desinstalar la app de Magisk cuando Custos ya tenga root, y el root se conserva. No lo hemos probado con Custos: hazlo en casa, reinicia y comprueba que dice **Protegido**. No uses nunca la opción de desinstalar que hay dentro de Magisk, porque quita el root.
- Custos no tiene un perfil falso ni un PIN señuelo. No oculta que lo usas.
- En algunos países, negarte a desbloquear un teléfono o borrar datos puede tener consecuencias legales. El modo pánico borra archivos de inicio de sesión. Custos no puede decirte qué es legal donde estás. Pregunta a un abogado.

# Lo que Custos no puede hacer
> Límites que debes conocer

- **No sirve si les desbloqueas el teléfono.** Con el teléfono abierto, todo lo que tú ves se puede ver o copiar a mano.
- **No detiene a quien tenga tu PIN.** Puede desbloquear el teléfono, usar el root y deshacer Custos.
- **No quita la clave de cifrado de la memoria.** Mientras el teléfono esté encendido y se haya desbloqueado una vez, la clave sigue ahí. Solo se va al apagarlo o reiniciarlo.
- **No detiene ataques al hardware**, ni fallos desconocidos de Android o del chip.
- **No puede bloquear el modo seguro de Magisk.** El modo pánico bloquea el de Android. Pero mantener pulsado bajar volumen al principio del arranque hace que Magisk se salte Custos, y dos arranques fallidos seguidos también pueden hacerlo. Seguirán necesitando tu PIN, pero Custos no vigila el USB durante ese arranque. El modo pánico vuelve en el siguiente arranque normal, y la app te avisa de que el teléfono arrancó sin Custos.
- **No hace seguro el root.** Un teléfono con root y el bootloader abierto es más fácil de atacar que uno intacto.
- **No protege lo que está en la nube.** Cerrar la sesión en el teléfono no cierra tu cuenta en otros sitios.
- **No está demostrado contra ningún producto forense.** Cierra las entradas que suelen usar, pero nadie ha probado Custos contra ellos.

# El menú ⋮
> Qué hace cada opción

- **Repetir el tutorial**: muestra otra vez el tutorial del primer uso. Tiene un ensayo que no toca tu teléfono.
- **Ajustes**: interruptores para **Bajar volumen 5 veces**, **Extraer la SIM**, **Reiniciar al entrar en pánico** y **PIN para abrir Custos**. Aparece cuando el motor de la app está activo y al día.
- **Buscar una versión nueva**: abre la página de descargas en tu navegador. La visita queda en el historial.
- **Copiar diagnóstico**: copia un informe técnico que puedes pegar cuando pidas ayuda. No incluye tu frase. Sí incluye tu versión de Android y la actividad reciente de Custos, así que léelo antes de compartirlo.
- **Probar el modo pánico**: es el modo pánico real. Si no puedes salir con tu frase, termina solo a los 5 minutos. Nunca reinicia el teléfono. No lo reinicies tú durante la prueba, porque entonces el modo pánico se queda activado.
- **Usar el motor de la app**: aparece si el trabajo lo hace el antiguo módulo de Magisk. Le pasa el trabajo a la app.
- **Borrar el módulo de Magisk**: aparece cuando el trabajo ya lo hace la app. El módulo antiguo ya no hace falta.
- **Volver al módulo**: deshace el cambio, si el módulo sigue ahí.
- **Quitar el motor**: apaga Custos.

Durante el modo pánico el menú solo ofrece **Copiar diagnóstico**.

# Actualizar
> Versiones nuevas de la app

1. Abre el menú ⋮, elige **Buscar una versión nueva** y descarga el APK nuevo. Es la página Releases de E1DIGITALPF/Custos en GitHub.
2. Instálalo encima del anterior. Se conservan tu frase y tus ajustes.
3. Abre Custos. Si dice **Esta app trae otra versión del motor**, toca **Actualizar motor**.
4. Reinicia el teléfono.

La app no tiene permiso de internet, así que no puede avisarte de que hay una versión nueva.

Si Android se niega a instalarlo, el APK está firmado con otra clave. No desinstales el anterior sin haber usado antes **Quitar el motor**.

# Quitar Custos
> En este orden

1. Abre el menú ⋮ y elige **Quitar el motor**.
2. Reinicia el teléfono.
3. Desinstala la app.

Android no deja desinstalar apps durante el modo pánico, así que sal de él primero.

Si solo desinstalas la app, Custos sigue funcionando y te quedas sin pantalla para controlarlo. Si te pasa, instala la app otra vez y empieza por el paso 1.

El PIN de la app se borra al quitar el motor. Tu frase, tus ajustes y los registros de actividad se quedan en una carpeta privada. Para borrarlos también, ejecuta esto en una terminal con root:

    su -c 'rm -rf /data/adb/custos'

# Cuando algo falla
> Problemas comunes y qué probar

## "Custos necesita root"

Abre Magisk, entra en Superusuario y activa Custos. Si no está en la lista, toca **+** para buscarlo. Después toca **Reintentar**.

## "Protección incompleta"

Reinicia el teléfono y espera un minuto. Si sigue habiendo un vigilante parado, usa **Copiar diagnóstico** para pedir ayuda.

## Los botones de volumen no hacen nada

Comprueba que **Botones de pánico** dice **Activo**. Pulsa las cinco veces en 3 segundos, sin mantener. Puede que algunos teléfonos llamen a sus botones de otra forma. En ese caso usa el botón rojo de la app.

## Entra en alerta una y otra vez

Es normal durante unos 30 segundos después de actualizar el sistema o cambiar la SIM. Si te pasa todos los días, copia el diagnóstico.

## La red no vuelve después del modo pánico

Si el modo avión ya estaba encendido antes del pánico, Custos lo deja encendido. Activa y quita el modo avión. Si no basta, reinicia el teléfono.

## La huella no funciona después del modo pánico

Desbloquea una vez con tu PIN. Si sigue sin funcionar, revisa la huella en los ajustes de Android.

## El ordenador no ve el teléfono

Eso es lo que hace Custos. Mira **USB y depuración**.

## El teléfono no arranca bien

Cuando aparezca el logo de la marca, mantén pulsado bajar volumen hasta que arranque Android. Ese es el modo seguro de Magisk, y Custos no arranca ahí. También desactiva tus módulos de Magisk, así que vuelve a activarlos en Magisk. Después reinicia con normalidad. Si el problema vuelve, borra el motor desde una terminal con root y reinicia:

    su -c 'for r in no_safe_boot no_debugging_features no_usb_file_transfer no_uninstall_apps; do pm set-user-restriction $r 0; done; rm -rf /data/adb/custos-app'

# Ajustes avanzados
> Para quien usa una terminal

Casi todo el mundo tiene bastante con **Ajustes**, en el menú ⋮. Lo demás necesita una terminal con root.

## Reiniciar al entrar en pánico

Enciende **Reiniciar al entrar en pánico** en **Ajustes**. Saca la clave de cifrado de la memoria, algo que no hace nada más en el modo pánico. El teléfono se reinicia al momento, así que puede que no termine de cerrar la sesión de tus apps. Después necesitas tu PIN y luego tu frase.

## Disparadores

Están en este archivo, y los cambios se aplican al momento:

    /data/adb/custos/triggers.conf

- `volume_down:5:3:enabled` significa 5 pulsaciones en 3 segundos. Para que haya menos accidentes, sube el primer número.
- `sim_removed:alert` puede ser `enabled` (pánico directo) o `disabled`.
- `alert_timeout:30` es lo que dura una alerta, en segundos.
- `failsafe_hours:72` es cuándo termina solo el modo pánico. Con 0 no termina nunca.

Escribir `disabled` en el último campo apaga `volume_down`, `power_button` o `airplane_toggle`. **Cuidado:** sin el atajo del volumen, el botón rojo de la app es la única forma de activar tú el modo pánico.

# Tu privacidad
> Qué guarda Custos y qué envía

Custos no envía nada. La app no tiene permiso de internet y no hay cuentas, anuncios ni estadísticas. Esta guía está dentro de la app y funciona sin conexión.

En el teléfono, en una carpeta que solo puede leer root, guarda:

- El hash de tu frase, no la frase.
- El estado actual y tus ajustes.
- El hash del PIN de la app, si lo usas. Está en otra carpeta, cifrada hasta que desbloqueas el teléfono por primera vez.
- Registros con la fecha de cada pánico, cada intento de salir y cada problema de arranque.

Esos registros pueden mostrar que usaste el modo pánico. Si lo prefieres, bórralos:

    su -c 'rm -f /data/adb/custos/*.log'

Las capturas de pantalla están bloqueadas mientras se ve una casilla de la frase o del PIN. Android no incluye Custos en sus copias de seguridad.

# Cómo funciona por dentro
> Para curiosos

La app lleva dentro el motor: un conjunto de scripts, los mismos que usaba el antiguo módulo de Magisk. Al activar Custos, la app los copia en `/data/adb/custos-app` y deja dos archivos pequeños en las carpetas de arranque de Magisk, `post-fs-data.d` y `service.d`. Por eso arranca con el teléfono sin necesitar un módulo.

- Una comprobación temprana busca señales de manipulación antes de que Android termine de arrancar.
- Un vigilante cuida el USB, otro ADB y otro los botones.
- Un guardián revisa cada 30 segundos y vuelve a arrancar un vigilante si se para.
- Un temporizador termina el modo pánico a las 72 horas.

La app solo habla con el motor. Si la cierras, o si la cierra Android, la protección sigue.

Es software libre. El código y la documentación técnica están en GitHub, en E1DIGITALPF/Custos.
