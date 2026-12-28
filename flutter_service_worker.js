'use strict';
const MANIFEST = 'flutter-app-manifest';
const TEMP = 'flutter-temp-cache';
const CACHE_NAME = 'flutter-app-cache';

const RESOURCES = {"index.html": "bdd508de8b6baa10495b0199e49f6073",
"/": "bdd508de8b6baa10495b0199e49f6073",
"manifest.json": "ee1dfb4abb44e1acfa72be36374c389b",
"version.json": "5871368730c0f00c8cff71ab6654c7ca",
"flutter.js": "888483df48293866f9f41d3d9274a779",
"assets/AssetManifest.bin": "159a4592c455199f37c212def6e37a44",
"assets/fonts/MaterialIcons-Regular.otf": "f2394404e7682d6ba8cfbeeae6c78a07",
"assets/NOTICES": "80c19a8fc4d0d0b07985396c418947ce",
"assets/AssetManifest.bin.json": "b64aa042cfe9db3710355fbfb5ced773",
"assets/assets/fonts/Tinos/Tinos-BoldItalic.ttf": "b2dae0319dc8c8fc868ea774fe0132e5",
"assets/assets/fonts/Tinos/Tinos-Regular.ttf": "438e0ee84c6ad55a7fbd384b82e40808",
"assets/assets/fonts/Tinos/Tinos-Italic.ttf": "7f7897192eca9592d8f241076beb6ce6",
"assets/assets/fonts/Tinos/Tinos-Bold.ttf": "7ec28e6fb15ad90f2f6e704b5c175edb",
"assets/assets/fonts/Tinos/OFL.txt": "9f72222ea730de544131fb6e90924190",
"assets/assets/fonts/Roboto/Roboto-VariableFont_wdth.ttf": "3aa911d4a1e76c8946952fe744ce7434",
"assets/assets/maps/floor2-all.png": "6c0b89af88d91380ed4f655c72af56d0",
"assets/assets/maps/floor1-mold.png": "3c36b9f261ca36ef6e3246849bb6d959",
"assets/assets/maps/floor1-warehouse.png": "60640d44f939db2a7cb5860a2c36f32f",
"assets/assets/maps/layout/factoryC-f1.png": "a7d744d3e63dbbe4bab7447703d5f187",
"assets/assets/maps/layout/factoryA-f1.json": "0b3d41ca15baa5fecac38ad2182ac557",
"assets/assets/maps/layout/factoryB-f1.png": "f567d7704f3c8e97968d5f024f2185a7",
"assets/assets/maps/layout/factoryC-f1_overview.png": "6b7986c8f5d308945648a7b69c2a3249",
"assets/assets/maps/layout/factoryA-f1.png": "04f584ccc10bae7fa25c649aa6b0fd48",
"assets/assets/maps/layout/factoryA-f1_overview.png": "a2776f18e1a75cd5f697ec21e6b99706",
"assets/assets/maps/layout/factoryB-f1.json": "89eb44003aed785346aa3b8a30c2145b",
"assets/assets/maps/layout/index.json": "5f806237231b422f5b72ff6b7a3ffac8",
"assets/assets/maps/layout/factoryB-f1_overview.png": "542b09de337ff7b9f29358ac6b022a90",
"assets/assets/maps/layout/factoryC-f1.json": "b65c09127ddb59cf825c6d0b73dcd05c",
"assets/assets/maps/floor1-guide.png": "98371a4765551cf3201044912287a57a",
"assets/assets/maps/floor1-press.png": "954e884ff3dfb17ffd14480e7df39a73",
"assets/assets/flags/vn.png": "dba227b2b92bb9093fb1915a540bb72b",
"assets/assets/flags/favicon.png": "a405fa159a0f53fb0bb0d9e881192af0",
"assets/assets/flags/jp.png": "dd90ee975254298067fadf5ffffaf63f",
"assets/shaders/ink_sparkle.frag": "ecc85a2e95f5e9f53123dcaf8cb9b6ce",
"assets/packages/cupertino_icons/assets/CupertinoIcons.ttf": "33b7d9392238c04c131b6ce224e13711",
"assets/FontManifest.json": "bcad0575ae05c0002320ad8b0f71ea1a",
"assets/AssetManifest.json": "bc997f232747ca5c154e001813603c4f",
"icons/Icon-192.png": "d2372c7e9e3553cd0c6397d3c0585e34",
"icons/Icon-512.png": "2ae77e555046b53adaf4b90a0f650eba",
"icons/favicon-512.png": "98b49a20d419a06cf885fe567dfa3b46",
"icons/Icon-maskable-512.png": "2ae77e555046b53adaf4b90a0f650eba",
"icons/Icon-maskable-192.png": "d2372c7e9e3553cd0c6397d3c0585e34",
"icons/favicon-192.png": "30f01434366fbfd2dbe6fedc9771688e",
"canvaskit/skwasm.js": "1ef3ea3a0fec4569e5d531da25f34095",
"canvaskit/skwasm_heavy.js": "413f5b2b2d9345f37de148e2544f584f",
"canvaskit/chromium/canvaskit.js": "5e27aae346eee469027c80af0751d53d",
"canvaskit/chromium/canvaskit.js.symbols": "193deaca1a1424049326d4a91ad1d88d",
"canvaskit/chromium/canvaskit.wasm": "24c77e750a7fa6d474198905249ff506",
"canvaskit/skwasm_heavy.js.symbols": "3c01ec03b5de6d62c34e17014d1decd3",
"canvaskit/canvaskit.js": "140ccb7d34d0a55065fbd422b843add6",
"canvaskit/skwasm.js.symbols": "0088242d10d7e7d6d2649d1fe1bda7c1",
"canvaskit/canvaskit.js.symbols": "58832fbed59e00d2190aa295c4d70360",
"canvaskit/skwasm.wasm": "264db41426307cfc7fa44b95a7772109",
"canvaskit/skwasm_heavy.wasm": "8034ad26ba2485dab2fd49bdd786837b",
"canvaskit/canvaskit.wasm": "07b9f5853202304d3b0749d9306573cc",
"favicon.png": "3d962ecc7c35eb1dd4060c56d046110b",
"js/zxing.min.js": "bc4aee4e60193999c1917a1e14715007",
"js/jsQR.js": "c5749c2591188b6c833dbe21cfd56b04",
"flutter_bootstrap.js": "a09a7e372761bea1b4dfc5a0c285621e",
"main.dart.js": "de599338154ea2d7f29a4aca88ddce4b"};
// The application shell files that are downloaded before a service worker can
// start.
const CORE = ["main.dart.js",
"index.html",
"flutter_bootstrap.js",
"assets/AssetManifest.bin.json",
"assets/FontManifest.json"];

// During install, the TEMP cache is populated with the application shell files.
self.addEventListener("install", (event) => {
  self.skipWaiting();
  return event.waitUntil(
    caches.open(TEMP).then((cache) => {
      return cache.addAll(
        CORE.map((value) => new Request(value, {'cache': 'reload'})));
    })
  );
});
// During activate, the cache is populated with the temp files downloaded in
// install. If this service worker is upgrading from one with a saved
// MANIFEST, then use this to retain unchanged resource files.
self.addEventListener("activate", function(event) {
  return event.waitUntil(async function() {
    try {
      var contentCache = await caches.open(CACHE_NAME);
      var tempCache = await caches.open(TEMP);
      var manifestCache = await caches.open(MANIFEST);
      var manifest = await manifestCache.match('manifest');
      // When there is no prior manifest, clear the entire cache.
      if (!manifest) {
        await caches.delete(CACHE_NAME);
        contentCache = await caches.open(CACHE_NAME);
        for (var request of await tempCache.keys()) {
          var response = await tempCache.match(request);
          await contentCache.put(request, response);
        }
        await caches.delete(TEMP);
        // Save the manifest to make future upgrades efficient.
        await manifestCache.put('manifest', new Response(JSON.stringify(RESOURCES)));
        // Claim client to enable caching on first launch
        self.clients.claim();
        return;
      }
      var oldManifest = await manifest.json();
      var origin = self.location.origin;
      for (var request of await contentCache.keys()) {
        var key = request.url.substring(origin.length + 1);
        if (key == "") {
          key = "/";
        }
        // If a resource from the old manifest is not in the new cache, or if
        // the MD5 sum has changed, delete it. Otherwise the resource is left
        // in the cache and can be reused by the new service worker.
        if (!RESOURCES[key] || RESOURCES[key] != oldManifest[key]) {
          await contentCache.delete(request);
        }
      }
      // Populate the cache with the app shell TEMP files, potentially overwriting
      // cache files preserved above.
      for (var request of await tempCache.keys()) {
        var response = await tempCache.match(request);
        await contentCache.put(request, response);
      }
      await caches.delete(TEMP);
      // Save the manifest to make future upgrades efficient.
      await manifestCache.put('manifest', new Response(JSON.stringify(RESOURCES)));
      // Claim client to enable caching on first launch
      self.clients.claim();
      return;
    } catch (err) {
      // On an unhandled exception the state of the cache cannot be guaranteed.
      console.error('Failed to upgrade service worker: ' + err);
      await caches.delete(CACHE_NAME);
      await caches.delete(TEMP);
      await caches.delete(MANIFEST);
    }
  }());
});
// The fetch handler redirects requests for RESOURCE files to the service
// worker cache.
self.addEventListener("fetch", (event) => {
  if (event.request.method !== 'GET') {
    return;
  }
  var origin = self.location.origin;
  var key = event.request.url.substring(origin.length + 1);
  // Redirect URLs to the index.html
  if (key.indexOf('?v=') != -1) {
    key = key.split('?v=')[0];
  }
  if (event.request.url == origin || event.request.url.startsWith(origin + '/#') || key == '') {
    key = '/';
  }
  // If the URL is not the RESOURCE list then return to signal that the
  // browser should take over.
  if (!RESOURCES[key]) {
    return;
  }
  // If the URL is the index.html, perform an online-first request.
  if (key == '/') {
    return onlineFirst(event);
  }
  event.respondWith(caches.open(CACHE_NAME)
    .then((cache) =>  {
      return cache.match(event.request).then((response) => {
        // Either respond with the cached resource, or perform a fetch and
        // lazily populate the cache only if the resource was successfully fetched.
        return response || fetch(event.request).then((response) => {
          if (response && Boolean(response.ok)) {
            cache.put(event.request, response.clone());
          }
          return response;
        });
      })
    })
  );
});
self.addEventListener('message', (event) => {
  // SkipWaiting can be used to immediately activate a waiting service worker.
  // This will also require a page refresh triggered by the main worker.
  if (event.data === 'skipWaiting') {
    self.skipWaiting();
    return;
  }
  if (event.data === 'downloadOffline') {
    downloadOffline();
    return;
  }
});
// Download offline will check the RESOURCES for all files not in the cache
// and populate them.
async function downloadOffline() {
  var resources = [];
  var contentCache = await caches.open(CACHE_NAME);
  var currentContent = {};
  for (var request of await contentCache.keys()) {
    var key = request.url.substring(origin.length + 1);
    if (key == "") {
      key = "/";
    }
    currentContent[key] = true;
  }
  for (var resourceKey of Object.keys(RESOURCES)) {
    if (!currentContent[resourceKey]) {
      resources.push(resourceKey);
    }
  }
  return contentCache.addAll(resources);
}
// Attempt to download the resource online before falling back to
// the offline cache.
function onlineFirst(event) {
  return event.respondWith(
    fetch(event.request).then((response) => {
      return caches.open(CACHE_NAME).then((cache) => {
        cache.put(event.request, response.clone());
        return response;
      });
    }).catch((error) => {
      return caches.open(CACHE_NAME).then((cache) => {
        return cache.match(event.request).then((response) => {
          if (response != null) {
            return response;
          }
          throw error;
        });
      });
    })
  );
}
