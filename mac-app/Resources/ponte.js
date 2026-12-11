// Ponte entre a página e o app do Mac: salva os dados em disco e abre a janela "Salvar como".
(function () {
  const pending = {};
  let seq = 0;
  function call(op, args) {
    return new Promise((resolve, reject) => {
      const id = ++seq;
      pending[id] = { resolve, reject };
      window.webkit.messageHandlers.bridge.postMessage({ id, op, args });
    });
  }
  window.__bridgeReply = function (id, ok, value) {
    const p = pending[id];
    if (!p) return;
    delete pending[id];
    ok ? p.resolve(value) : p.reject(value);
  };
  function toBase64(data) {
    let bytes;
    if (typeof data === "string") bytes = new TextEncoder().encode(data);
    else if (data instanceof ArrayBuffer) bytes = new Uint8Array(data);
    else if (ArrayBuffer.isView(data)) bytes = new Uint8Array(data.buffer, data.byteOffset, data.byteLength);
    else throw { code: "bad_request", message: "Tipo de arquivo não suportado" };
    let bin = "";
    for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
    return btoa(bin);
  }
  const db = {
    doc(path) {
      return {
        set: (data) => call("dbSet", { path, json: JSON.stringify(data) }),
        get: () => call("dbGet", { path }).then((txt) => ({ exists: !!txt, data: () => (txt ? JSON.parse(txt) : undefined) })),
        onSnapshot(next, onError) {
          call("dbGet", { path })
            .then((txt) => next({ exists: !!txt, data: () => (txt ? JSON.parse(txt) : undefined) }))
            .catch((e) => onError && onError(e));
          return function () {};
        },
      };
    },
  };
  const downloads = {
    save: async ({ filename, data }) => call("save", { filename, b64: toBase64(data) }),
  };
  window.claude = {
    use: async (name) => (name === "db" ? db : name === "downloads" ? downloads : null),
  };
})();
