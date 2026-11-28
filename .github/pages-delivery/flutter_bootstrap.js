{{flutter_js}}
{{flutter_build_config}}

// Version both scripts so an already open browser receives the published build.
for (const build of _flutter.buildConfig.builds) {
  if (build.compileTarget === 'dart2js') {
    build.mainJsPath = `${build.mainJsPath || 'main.dart.js'}?v=__OCULUM_BUILD__`;
  }
}

const loading = document.getElementById('oculum-loading');
const loadingMessage = document.getElementById('oculum-loading-message');
const requiresRemoteImages = '__OCULUM_WEB_REMOTE_IMAGES__' === 'enabled';
const showStartupError = () => {
  loadingMessage.textContent = 'L’Occhio non si è aperto. Controlla la connessione e riprova.';
  document.getElementById('oculum-retry').hidden = false;
};

async function connectResourceCache() {
  const client = navigator.serviceWorker;
  if (!client || !/^[0-9a-f]{40}$/.test('__OCULUM_BUILD__')) {
    if (requiresRemoteImages) throw new Error('Resource worker unavailable');
    return;
  }
  let finished = false;
  let observeController;
  let channel;
  const controllerReady = async () => {
    const registration = await client.register(
      new URL('oculum_resource_worker.js', document.baseURI), {updateViaCache: 'none'},
    );
    if (requiresRemoteImages && registration.active && !registration.installing && !registration.waiting) {
      await registration.update().catch(() => {});
    }
    await client.ready;
    if (finished) return false;
    return new Promise(resolve => {
      let previous;
      observeController = () => {
        const controller = client.controller;
        if (!controller || controller === previous) return;
        previous = controller;
        channel?.port1.close();
        channel = new MessageChannel();
        channel.port1.onmessage = ({data}) => {
          if (!requiresRemoteImages || data === 'oculum-github-raw-v1') resolve(true);
        };
        try {
          controller.postMessage({
            type: 'oculum-release', commit: '__OCULUM_BUILD__', rawImages: requiresRemoteImages,
          }, [channel.port2]);
        } catch (_) {
          // A controller replaced while posting will be retried on controllerchange.
        }
      };
      client.addEventListener('controllerchange', observeController);
      observeController();
    });
  };
  let timer;
  try {
    const connected = await Promise.race([controllerReady(), new Promise(resolve => {
      timer = setTimeout(() => resolve(false), requiresRemoteImages ? 15000 : 2500);
    })]);
    if (!connected && requiresRemoteImages) throw new Error('Resource worker not ready');
  } catch (error) {
    if (requiresRemoteImages) throw error;
  } finally {
    finished = true;
    clearTimeout(timer);
    if (observeController) client.removeEventListener('controllerchange', observeController);
    channel?.port1.close();
  }
}

connectResourceCache().then(() => _flutter.loader.load({
  onEntrypointLoaded: async (engineInitializer) => {
    try {
      const appRunner = await engineInitializer.initializeEngine();
      await appRunner.runApp();
      loading.remove();
    } catch (_) {
      showStartupError();
    }
  },
})).catch(showStartupError);
