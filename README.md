# GBM Facturación (Flutter + CodeMagic)

Proyecto inicial para Android con:
- Pantalla GBM y dos servicios con los logos enviados.
- Presupuesto y comprobante interno Talonario X.
- Cuatro contadores independientes: Servicios/Presupuesto, Servicios/X, LED Flex/Presupuesto y LED Flex/X.
- Campos de cliente, domicilio opcional y teléfono.
- Renglones editables, cantidades, precios y total automático.
- Historial local por servicio.
- PDF individual o exportación por rango, con opción de compartir mediante el menú de Android/WhatsApp.
- Talonario X con X grande y aviso de comprobante interno sin validez fiscal.

## Compilar con GitHub y CodeMagic
1. Descomprimí el proyecto.
2. Subilo a un repositorio de GitHub.
3. En CodeMagic, conectá tu cuenta de GitHub y elegí este repositorio.
4. Seleccioná el workflow `gbm-android` de `codemagic.yaml`.
5. Ejecutá una compilación. Descargá el APK desde los artefactos de la compilación.

## Importante
- Este entorno de chat no puede publicar el repositorio en tu cuenta ni ejecutar una compilación de CodeMagic; el ZIP contiene el proyecto fuente listo para subir.
- El workflow genera el proyecto Android base con `flutter create .`.
- Para firma de producción, configurá un keystore en CodeMagic con el nombre `gbm_keystore`, o quitá temporalmente la sección `android_signing` para una compilación de prueba si el workflow de tu cuenta lo requiere.
- Los documentos se guardan localmente en el celular; no se sincronizan automáticamente entre dispositivos.
- Son presupuestos y comprobantes internos. La opción Talonario X no es una factura fiscal autorizada por ARCA.
