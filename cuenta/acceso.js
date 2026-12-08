import { supabaseUrl, publishableKey } from './config.js';

const access = document.querySelector('#access');
const message = document.querySelector('#message');
const login = document.querySelector('#login');
const enroll = document.querySelector('#enroll');
const setup = document.querySelector('#setup');
const authHelp = document.querySelector('#auth-help');
const verify = document.querySelector('#verify');
const code = document.querySelector('#code');
const cancel = document.querySelector('#cancel');
const game = document.querySelector('#game');
const status = document.querySelector('#save-status');
const accountName = document.querySelector('#account-name');
const accountInitials = document.querySelector('#account-initials');
const accountPhoto = document.querySelector('#account-photo');
const reload = document.querySelector('#reload');
const logout = document.querySelector('#logout');

let client;
let userId;
let factorId;
let saved = '';
let revision = 0;
let pending;
let saving;
let retry;
let conflict = false;

async function run(control, action) {
  control.disabled = true;
  try {
    await action();
  } catch (error) {
    message.textContent = error.message || 'No se pudo establecer la conexión. Inténtalo de nuevo.';
    message.classList.add('error');
  } finally {
    control.disabled = false;
  }
}

function notice(text) {
  message.textContent = text;
  message.classList.remove('error');
}

function setSaveStatus(state, text) {
  status.dataset.state = state;
  status.textContent = text;
}

function setAccountProfile(metadata) {
  const name = [metadata?.full_name, metadata?.name, metadata?.preferred_username]
    .find(value => typeof value === 'string' && value.trim())?.trim() || 'Cuenta de Google';
  accountName.textContent = name;
  accountName.title = name;
  accountInitials.textContent = name.split(/\s+/u).slice(0, 2)
    .map(word => word.match(/[\p{L}\p{N}]/u)?.[0] || '').join('').toLocaleUpperCase('es') || 'K';

  for (const picture of [metadata?.picture, metadata?.avatar_url]) {
    if (typeof picture !== 'string') continue;
    try {
      const url = new URL(picture);
      if (url.protocol === 'https:' && url.hostname.endsWith('.googleusercontent.com') && !url.username && !url.password) {
        accountPhoto.addEventListener('load', () => { accountPhoto.hidden = false; }, { once: true });
        accountPhoto.src = url.href;
        break;
      }
    } catch {
      // Use the initials when Google supplies no usable profile photo.
    }
  }
}

function enrollmentError(error) {
  const code = error.code;
  if (code === 'mfa_totp_enroll_not_enabled' || code === 'mfa_totp_verify_not_enabled') {
    return new Error('El autenticador está deshabilitado en Supabase. Activa el registro y la verificación de TOTP en Authentication → Multi-Factor.');
  }
  if (code === 'session_not_found' || code === 'bad_jwt' || error.status === 401) {
    return new Error('Tu sesión caducó. Cierra sesión y vuelve a entrar con Google.');
  }
  const reference = typeof code === 'string' && /^[a-z0-9_]+$/.test(code)
    ? code
    : Number.isInteger(error.status) ? `HTTP ${error.status}` : 'sin conexión';
  return new Error(`No se pudo vincular el autenticador. Referencia: ${reference}.`);
}

async function start() {
  if (!supabaseUrl || !publishableKey) {
    notice('El acceso en línea de KORA está pendiente de configuración.');
    return;
  }
  const { createClient } = await import('https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.120.0/+esm');
  client = createClient(supabaseUrl, publishableKey, { auth: { flowType: 'pkce' } });
  const { data, error } = await client.auth.getSession();
  if (error) throw new Error('No se pudo iniciar la sesión. Recarga la página e inténtalo de nuevo.');
  if (!data.session) {
    notice('Entra con Google para guardar y recuperar tu aventura.');
    login.hidden = false;
    return;
  }

  userId = data.session.user.id;
  setAccountProfile(data.session.user.user_metadata);
  login.hidden = true;
  cancel.hidden = false;
  client.auth.onAuthStateChange((event, session) => {
    if (event === 'SIGNED_OUT' || (session && session.user.id !== userId)) {
      window.removeEventListener('beforeunload', warnUnsaved);
      window.location.replace(new URL('./', location.href));
    }
  });
  await resume();
}

async function resume() {
  const { data: assurance, error } = await client.auth.mfa.getAuthenticatorAssuranceLevel();
  if (error) throw new Error('No se pudo comprobar el segundo factor. Recarga la página.');
  if (assurance.currentLevel === 'aal2') {
    await openGame();
    return;
  }
  const { data: factors, error: factorsError } = await client.auth.mfa.listFactors();
  if (factorsError) throw new Error('No se pudo consultar el autenticador. Recarga la página.');
  authHelp.hidden = false;
  const factor = factors.totp[0];
  if (factor) {
    factorId = factor.id;
    notice('Introduce el código de seis dígitos de tu autenticador.');
    verify.hidden = false;
    code.focus();
  } else {
    notice('Vincula un autenticador para proteger tu cuenta de KORA.');
    enroll.hidden = false;
  }
}

async function openGame() {
  notice('Cargando tu partida…');
  const { data, error } = await client.from('kora_partidas')
    .select('revision,progreso').eq('user_id', userId).maybeSingle();
  if (error) throw new Error('No se pudo cargar tu partida. Recarga la página para volver a intentarlo.');
  revision = data?.revision ?? 0;
  saved = data ? JSON.stringify(data.progreso) : '';
  setSaveStatus(data ? 'ready' : 'idle', data ? 'Partida sincronizada' : 'Conectado · Sin partida guardada');

  window.KoraCloud = { loadSave: () => saved, queueSave };
  access.hidden = true;
  document.body.className = 'cloud-game';
  document.querySelector('#toolbar').hidden = false;
  game.hidden = false;
  game.src = 'game/index.html?release=43d6c26';
  game.addEventListener('load', () => game.focus(), { once: true });
  window.addEventListener('beforeunload', warnUnsaved);
}

function warnUnsaved(event) {
  if (pending || saving) {
    event.preventDefault();
    event.returnValue = '';
  }
}

function queueSave(value) {
  if (conflict || typeof value !== 'string' || value.length > 65536) return;
  pending = JSON.parse(value);
  setSaveStatus('saving', 'Guardando partida…');
  if (!retry) void flush();
}

async function flush() {
  if (saving) return saving;
  if (!pending || conflict) return;
  saving = drainQueue();
  try {
    await saving;
  } finally {
    saving = undefined;
  }
}

async function drainQueue() {
  while (pending && !conflict) {
    const progreso = pending;
    pending = undefined;
    const next = revision + 1;
    const table = client.from('kora_partidas');
    const query = revision === 0
      ? table.insert({ user_id: userId, revision: next, progreso })
      : table.update({ revision: next, progreso, updated_at: new Date().toISOString() })
        .eq('user_id', userId).eq('revision', revision);
    let result;
    try {
      result = await query.select('revision').abortSignal(AbortSignal.timeout(10000)).maybeSingle();
    } catch {
      result = { error: true };
    }
    if (result.error?.code === '23505' || (!result.error && !result.data)) {
      conflict = true;
      pending = undefined;
      setSaveStatus('warning', 'Hay una partida más reciente en otra sesión.');
      reload.hidden = false;
      return;
    }
    if (result.error) {
      pending ??= progreso;
      setSaveStatus('warning', 'Sin sincronizar. Reintentando…');
      clearTimeout(retry);
      retry = setTimeout(() => {
        retry = undefined;
        void flush();
      }, 3000);
      return;
    }
    revision = result.data.revision;
    saved = JSON.stringify(progreso);
  }
  setSaveStatus('ready', 'Partida sincronizada');
}

login.addEventListener('click', () => run(login, async () => {
  const { error } = await client.auth.signInWithOAuth({
    provider: 'google',
    options: { redirectTo: new URL('./', location.href).href },
  });
  if (error) throw new Error('Google no pudo abrir el inicio de sesión. Inténtalo de nuevo.');
}));

enroll.addEventListener('click', () => run(enroll, async () => {
  const { data, error } = await client.auth.mfa.enroll({
    factorType: 'totp',
    issuer: 'KORA',
    friendlyName: `KORA ${crypto.randomUUID()}`,
  });
  if (error) throw enrollmentError(error);
  factorId = data.id;
  document.querySelector('#qr').src = data.totp.qr_code;
  document.querySelector('#secret').value = data.totp.secret;
  notice('Escanea el QR con tu autenticador e introduce el código de seis dígitos.');
  enroll.hidden = true;
  setup.hidden = false;
  verify.hidden = false;
  code.focus();
}));

verify.addEventListener('submit', (event) => {
  event.preventDefault();
  void run(verify.querySelector('button'), async () => {
    const { error } = await client.auth.mfa.challengeAndVerify({ factorId, code: code.value });
    if (error) {
      code.select();
      throw new Error('No se pudo verificar el código. Prueba con el siguiente código del autenticador.');
    }
    code.value = '';
    document.querySelector('#qr').removeAttribute('src');
    document.querySelector('#secret').value = '';
    verify.hidden = true;
    setup.hidden = true;
    await openGame();
  });
});

async function signOut(control) {
  control.disabled = true;
  try {
    await flush();
    if (pending) {
      setSaveStatus('warning', 'Espera a que se sincronice la partida antes de salir.');
      return;
    }
    const { error } = await client.auth.signOut({ scope: 'local' });
    if (error) throw error;
    window.location.replace(new URL('./', location.href));
  } catch {
    const errorMessage = 'No se pudo cerrar sesión. Inténtalo de nuevo.';
    if (access.hidden) setSaveStatus('warning', errorMessage);
    else message.textContent = errorMessage;
  } finally {
    control.disabled = false;
  }
}

cancel.addEventListener('click', () => signOut(cancel));
logout.addEventListener('click', () => signOut(logout));
reload.addEventListener('click', () => location.reload());

void run(login, start);
