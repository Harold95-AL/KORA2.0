try {
  if (window.parent !== window && window.parent.KoraCloud) {
    window.KoraCloud = window.parent.KoraCloud;
  }
} catch {
  // A cross-origin embed has no access to the account portal.
}
