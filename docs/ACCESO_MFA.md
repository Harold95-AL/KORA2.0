# Acceso universitario de KORA

## Preparar la demostración

1. Ejecuta `JUGAR_CON_MFA.bat`. Godot vuelve a exportar el juego y el servidor espera en el puerto local 8787.
2. Abre [KORA local](http://127.0.0.1:8787/) en tu navegador y elige **Crear cuenta**.
3. Usa un correo de prueba, por ejemplo `evaluacion@example.test`, y una contraseña de al menos 12 caracteres. El correo identifica la cuenta y puede ser ficticio.
4. En una app autenticadora, añade una cuenta con **clave manual**, selecciona **Basada en tiempo** y copia la clave que muestra KORA. Introduce el código de seis dígitos para completar el alta.
5. Para mostrar la verificación a los evaluadores, cierra sesión y vuelve a entrar con la contraseña y un código nuevo. Si el código de alta todavía está en la app, espera a que cambie.

## Qué demuestra

El primer paso valida correo y contraseña. El segundo comprueba un código TOTP generado con la clave inscrita en la app y la hora actual. Cada código aceptado se consume para evitar su reutilización. Las solicitudes de ingreso y el reto MFA tienen límites de intentos. La contraseña se guarda como hash con sal mediante scrypt. SQLite guarda las cuentas y cifra las claves del autenticador con una clave separada en la misma carpeta de datos. En local esa carpeta es `.local/kora-auth/`.

El servidor entrega la build y sus archivos de juego mediante una sesión tras el segundo paso. Las sesiones vencen al cerrar sesión, al reiniciar el servidor o al llegar a cuatro horas. La demostración escucha en la interfaz local y la exportación va a `builds/universidad/web-mfa/`.

Para repetir las pruebas del protocolo después de exportar, ejecuta `node --test tools/auth/server.test.mjs`.

## Publicar con cuentas persistentes

El paquete autenticado requiere un alojamiento que ejecute el servidor. GitHub Pages sirve la demo estática. El paquete contiene la exportación de KORA y el servidor de acceso. Las cuentas locales y sus claves permanecen fuera del ZIP.

**VPS con Docker**. Descomprime el ZIP en el servidor y apunta un dominio o subdominio al VPS. Permite TCP 80 y 443 en el servidor y ejecuta desde la carpeta descomprimida:

```sh
export KORA_DOMAIN=jugar.tu-dominio.com
docker compose -f deploy/mfa/compose.yaml up -d --build
```

Caddy atiende HTTPS. El puerto interno de Node queda en la red de Docker y el volumen `accounts` conserva SQLite y su clave tras reinicios y despliegues. Conserva ambos archivos juntos en las copias de seguridad. El encabezado con la IP del visitante se acepta porque Caddy lo reemplaza y el puerto de Node queda privado.

**Alojamiento con HTTPS gestionado**. Usa el Dockerfile con la raíz del paquete como contexto y monta un volumen persistente en `/var/lib/kora`. Configura `KORA_AUTH_PUBLIC_URL` con el origen público HTTPS sin barra final y usa `/salud` para la salud del servicio. Despliega una sola instancia. Si configuras un proxy propio, puedes activar `KORA_AUTH_TRUST_PROXY=1` únicamente si el proxy reemplaza `X-Kora-Client-IP` y es el único con acceso al puerto interno.

Después del despliegue, registra una cuenta desde otro dispositivo, confirma el TOTP, abre KORA y comprueba que la cuenta puede volver a entrar tras reiniciar el servicio. El correo funciona como identificador. La verificación del buzón, el envío de mensajes y la recuperación automática de cuentas son funciones pendientes.

Para preparar otro ZIP en Windows, exporta con `JUGAR_CON_MFA.bat` y ejecuta `powershell -ExecutionPolicy Bypass -File tools/empacar_mfa.ps1`.
