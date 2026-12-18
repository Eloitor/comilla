<p align="center"><img src="docs/images/comilla.png" width="104" alt="Las comillas sonrientes de Comilla"></p>
<h1 align="center">Comilla</h1>
<p align="center">
  <strong>Escribe con los labios en tu Mac.</strong><br>
  Inglés y español · Chip de Apple · macOS 26.2 o posterior · <a href="CHANGELOG.md">v0.3.0</a><br>
  <a href="README.md">English</a> · <a href="#instalación">Instalación</a> · <a href="#primer-uso">Primer uso</a>
</p>

Haz clic en un campo de texto. Pulsa <kbd>Control</kbd> + <kbd>P</kbd> y vocaliza una frase en silencio. Comilla lee tus labios con la cámara. Escribe las palabras poco a poco donde está el cursor. Pulsa las mismas teclas para terminar. Funciona sin micrófono, sin portapapeles y sin cuenta.

<p align="center"><img src="docs/images/ready.png" width="340" alt="Ventana de Comilla con la cámara apagada y los dos idiomas disponibles"></p>

**Función experimental.** Algunas palabras se ven iguales en los labios. La lectura en silencio es especialmente difícil. Comilla puede omitir palabras o interpretar mal una frase entera. Prueba primero con frases guardadas. Revisa el texto antes de enviarlo o ejecutar un comando. Consulta los [resultados de las pruebas](docs/evaluation.md).

## Instalación

La versión 0.3.0 se distribuye como código fuente para investigación y estudio privado. Lee las [condiciones de los modelos](docs/models.md). El archivo de código fuente no contiene los modelos.

Necesitas un Mac con chip de Apple, macOS 26.2 o posterior y una cámara. La primera instalación requiere conexión a Internet. Deja unos 6 GB libres después de instalar Xcode. La descarga de los dos modelos ocupa unos 1,4 GB. La aplicación completa ocupa unos 922 MiB.

1. Instala [Xcode](https://developer.apple.com/xcode/) 26.4 o posterior con Swift 6.3 o posterior. Ábrelo y completa la configuración. Selecciona Xcode en **Settings → Locations → Command Line Tools**.
2. Instala [uv](https://docs.astral.sh/uv/getting-started/installation/). Si usas Homebrew, ejecuta `brew install uv` en Terminal.
3. Descomprime `Comilla-0.3.0-source.zip` en Descargas. Si has clonado el repositorio, abre Terminal en la raíz y omite el primer comando.
4. Guarda el texto pendiente. Sal de Comilla o de Silent Prompt si está abierto.

```sh
cd ~/Downloads/Comilla-0.3.0
Scripts/install.sh
open ~/Applications/Comilla.app
```

El instalador comprueba los archivos, compila la aplicación y la firma en tu Mac. Al actualizar, guarda una copia de la versión anterior. No necesita permisos de administrador.

**Si solo aparece inglés**, es posible que Google Drive haya limitado la descarga del modelo en español. Sal de Comilla. Vuelve a la carpeta del código fuente y ejecuta `Scripts/install.sh both` más tarde. Con esta opción, el instalador solo sustituye la aplicación si tiene los dos modelos. Consulta las [instrucciones de descarga manual](docs/models.md#add-spanish).

## Primer uso

Los botones de la aplicación están en inglés. La opción **Español** cambia el idioma del dictado.

1. Elige **Español**. Pulsa **Continue to camera access**. Permite el acceso a la cámara.
2. Para escribir en otras aplicaciones, pulsa **Open Accessibility Settings**. Activa **Comilla** en **Ajustes del Sistema → Privacidad y seguridad → Accesibilidad**. Para practicar solo con la cámara, elige **Try in Comilla without direct typing**.
3. Pulsa **Done**. Haz clic en un campo de texto o en la línea de comandos de Orca. El primer grupo de palabras puede sustituir el texto seleccionado.
4. Pulsa **Control P** o **⌘P**. Espera a que aparezca la imagen de tus labios. Mira a la cámara con buena luz. Vocaliza una frase corta, por ejemplo «Hasta mañana».
5. Mantén el cursor en su sitio. Haz una pausa entre frases. Pulsa de nuevo el atajo para terminar. Espera a que aparezcan las últimas palabras. Comilla nunca pulsa Intro.

Haz clic en las comillas de la barra de menús. Elige **… → Setup…** para repetir la configuración. Elige **… → Quit Comilla** para salir.

## Frases guardadas

En **Saved phrases**, escribe una frase por línea. Usa palabras para los números. Activa **Match only these phrases** y pulsa **Save**. Vocaliza una sola frase de menos de diez segundos. Haz una pausa de un segundo. Comilla intenta reconocer la frase completa y conserva la ortografía y la puntuación que guardaste. Puede elegir otra frase o descartar la entrada.

Puedes guardar hasta 50 frases de 160 caracteres por idioma. Desactiva **Match only these phrases** para volver al dictado libre.

## Si algo falla

- **Accesibilidad ya está activada.** Tras una actualización, el permiso puede corresponder a la copia anterior. En Accesibilidad, selecciona solo la entrada antigua de Comilla o Silent Prompt. Pulsa **−**. Pulsa **+** y elige `~/Applications/Comilla.app`. Activa el interruptor. Vuelve a Comilla.
- **Has cambiado de campo.** Detén el dictado. Selecciona el campo correcto. Pulsa **Insert** en la barra flotante. Si ya no aparece, elige **Insert in a field…** en Comilla. Solo se insertan las palabras pendientes.
- **Necesitas imprimir o recuperar un comando.** Desactiva **⌘P** para imprimir. Desactiva **Ctrl P** para recuperar el historial del terminal. Puedes iniciar el dictado con el otro atajo o con **Start dictation**.
- **Solo funciona la vista previa.** Comprueba los permisos. Prueba con un campo de texto normal. Algunos editores no permiten escribir de esta forma.

## Privacidad y licencia

Tras la instalación, Comilla funciona sin conexión. Procesa el vídeo en la memoria del Mac. No guarda vídeos ni un historial de dictados. Guarda los ajustes y las frases en las preferencias locales. Accesibilidad permite leer el campo activo y la selección. Comilla comprueba el foco antes de escribir y evita los campos de contraseña. El destino decide qué hacer con el texto que recibe.

El código original usa la [licencia MIT](LICENSE). Los modelos y las bibliotecas tienen [condiciones propias](docs/models.md). Consulta la [guía de uso y actualización](docs/guide.md) y la [guía de contribución](CONTRIBUTING.md) en inglés.
