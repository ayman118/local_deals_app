const { createServer } = require("node:http");

// The Firefox build uses same-origin API URLs, so it can follow a new port.
// Android clients are configured for a fixed port and must not silently move.
module.exports = function listen(app, port, allowFallback, ready) {
  const server = createServer(app);
  function bind(requested) {
    function onError(error) {
      server.off("listening", onReady);
      if (allowFallback && requested !== 0 &&
          ["EADDRINUSE", "EACCES"].includes(error.code)) {
        console.warn("Port %d indisponible (%s). Recherche d’un port libre…", requested, error.code);
        bind(0);
        return;
      }
      console.error("Démarrage impossible :", error.message);
      process.exitCode = 1;
    }
    function onReady() {
      server.off("error", onError);
      ready(server.address().port);
    }
    server.once("error", onError);
    server.once("listening", onReady);
    server.listen(requested, "127.0.0.1");
  }
  bind(port);
  return server;
};
