# KORA en línea

La versión universitaria usa GitHub Pages para servir el juego y Supabase para administrar cuentas y partidas. El jugador entra con Google, verifica un código de su app autenticadora y puede continuar la campaña desde otro navegador con la misma cuenta.

## Preparar las cuentas

1. Crea un proyecto Free llamado **KORA**. En el panel, copia la **Project URL** y la clave **Publishable key** que empieza con `sb_publishable_`. Se pueden compartir para configurar la web. [Supabase Dashboard](https://supabase.com/dashboard)
2. En Supabase, abre **Authentication → URL Configuration** y usa `https://harold95-al.github.io/KORA2.0/cuenta/` como **Site URL** y como URL de redirección permitida. [Redirecciones de Supabase](https://supabase.com/docs/guides/auth/redirect-urls)
3. En **Google Auth Platform**, crea un cliente OAuth de tipo **Web application**. Añade como **Authorized redirect URI** el callback de Google que muestra Supabase. Suele ser `https://TU-PROYECTO.supabase.co/auth/v1/callback`. En **Testing**, agrega los correos que participarán en la prueba si Google los requiere. [Configuración de Google para Supabase](https://supabase.com/docs/guides/auth/social-sign-in/auth-google)
4. En Supabase, habilita **Google** en **Authentication → Sign In / Providers**. Pega el ID y el secreto de Google directamente en ese panel. En **Multi-Factor Authentication**, comprueba que el autenticador TOTP permita registrar y verificar factores. [TOTP en Supabase](https://supabase.com/docs/guides/auth/auth-mfa/totp)
5. En **SQL Editor**, ejecuta [partidas.sql](../deploy/cloud/partidas.sql). Las políticas permiten leer y escribir únicamente la partida de la propia cuenta tras verificar el segundo factor. Guarda el secreto de Google, las claves privadas de Supabase y la contraseña de la base de datos fuera del repositorio.

## Exportar y probar

```powershell
pwsh -File tools/empacar_nube.ps1 -SupabaseUrl 'https://TU-PROYECTO.supabase.co' -PublishableKey 'sb_publishable_…'
```

Publica el contenido de la carpeta generada en `builds/` como raíz de GitHub Pages. El comando también crea un ZIP. Sin parámetros exporta una copia sin configurar para probar el empaquetado.

1. Inicia sesión con una cuenta de prueba, vincula el autenticador, avanza a un checkpoint y espera a ver **Partida sincronizada**.
2. Cierra sesión y regresa con la misma cuenta desde otro navegador. Comprueba que **Continuar sesión** restaure el checkpoint, los mecanismos y las memorias.
3. Repite el inicio de sesión con otra cuenta y confirma que comienza con una partida independiente.

En la versión de cuentas, el selector de secciones queda reservado para la edición local para proteger el avance de campaña. Los archivos estáticos del juego son públicos en GitHub Pages. El acceso a las partidas se controla en Supabase.

## Mantener el guardado

En un proyecto de Supabase ya configurado, vuelve a ejecutar [partidas.sql](../deploy/cloud/partidas.sql) para aplicar las políticas y la validación de revisiones vigentes. El script conserva los guardados que ya existen.

Antes de cerrar el navegador o cambiar de equipo, espera a que aparezca **Partida sincronizada**. Si la conexión se interrumpe, el portal reintenta mientras siga abierto. Si otra sesión ya guardó una revisión más reciente, **Cargar partida más reciente** permite recuperarla tras confirmar que se descartan los cambios pendientes.
