try {
  if (window.parent !== window && window.parent.document.getElementById('game')?.contentWindow === window) {
    window.KoraCloud = window.parent.KoraCloud;
  }
} catch {
  // A cross-origin embed has no access to the account portal.
}
