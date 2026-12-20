/// Official release pins. Unknown archive members are never installed.
typedef LocalReviewFile = ({String source, int bytes, String sha256});

final class LocalReviewManifest {
  const LocalReviewManifest(
    this.runnerUrl,
    this.runnerBytes,
    this.runnerSha256,
    this.executable,
    this.files,
  );
  String get modelUrl =>
      'https://huggingface.co/unsloth/Qwen3.5-2B-GGUF/resolve/f6d5376be1edb4d416d56da11e5397a961aca8ae/Qwen3.5-2B-Q4_K_M.gguf';
  String get modelSha256 =>
      'aaf42c8b7c3cab2bf3d69c355048d4a0ee9973d48f16c731c0520ee914699223';
  int get modelBytes => 1280835840;
  String get modelLicenseUrl => 'https://www.apache.org/licenses/LICENSE-2.0';
  String get runnerLicenseUrl =>
      'https://github.com/ggml-org/llama.cpp/blob/b13548/LICENSE';
  final String runnerUrl;
  final int runnerBytes;
  final String runnerSha256;
  final String executable;
  final Map<String, LocalReviewFile> files;
  int get downloadBytes => modelBytes + runnerBytes;
  int get installedBytes =>
      modelBytes + files.values.fold<int>(0, (n, f) => n + f.bytes);
}

const windowsReviewManifest = LocalReviewManifest(
  'https://github.com/ggml-org/llama.cpp/releases/download/b13548/llama-b13548-bin-win-cpu-x64.zip',
  27731024,
  '1513a0fd44d607b42828b6499f56ff6b3c7a94bd91770e8305c90d408f44cbc6',
  'llama-completion.exe',
  {
    'LICENSE-LLVM-OpenMP': (
      source: 'LICENSE-LLVM-OpenMP',
      bytes: 19741,
      sha256:
          'fdad1758a9e1f9d5a81e18879b3406772115edc92c24bfa36b70c654f325e8e4',
    ),
    'ggml-base.dll': (
      source: 'ggml-base.dll',
      bytes: 889856,
      sha256:
          'bbf2baec09b11165e60c60e3e86f17b12eb141a525b5ea0961c1ca17bbe007f2',
    ),
    'ggml-cpu-alderlake.dll': (
      source: 'ggml-cpu-alderlake.dll',
      bytes: 1545728,
      sha256:
          'abcdadb7b566fe05acc3d8a2045be6123e64bc21ca70d314101db8dd95bf6d2b',
    ),
    'ggml-cpu-cannonlake.dll': (
      source: 'ggml-cpu-cannonlake.dll',
      bytes: 1783296,
      sha256:
          '0ed6c5523a3c3816c67c82934728610eb4a226a32c11b02525dfa5823b6937aa',
    ),
    'ggml-cpu-cascadelake.dll': (
      source: 'ggml-cpu-cascadelake.dll',
      bytes: 1751040,
      sha256:
          '461f37e2e5f57861da37d7c19cfbac2ea78496f18acaa71fb9d21991d8fbd0b2',
    ),
    'ggml-cpu-cooperlake.dll': (
      source: 'ggml-cpu-cooperlake.dll',
      bytes: 1760256,
      sha256:
          '4df41d419ec07e6a32b316d36492bfcb8f8d5fbc728848e8fc52cb42d6decbd2',
    ),
    'ggml-cpu-haswell.dll': (
      source: 'ggml-cpu-haswell.dll',
      bytes: 1554432,
      sha256:
          '9d07d4422c9c8b4351a9fc3596fec56e6708c6b377b3020022012b3adb28d66a',
    ),
    'ggml-cpu-icelake.dll': (
      source: 'ggml-cpu-icelake.dll',
      bytes: 1761792,
      sha256:
          'a88bdfb256aa9f81928c1012499d3f82551a2f3746765ead2feb6baf40620c5f',
    ),
    'ggml-cpu-ivybridge.dll': (
      source: 'ggml-cpu-ivybridge.dll',
      bytes: 1420800,
      sha256:
          'd925cdd7b49d8612ecbdf81f8ee5cf85cb694b6f74ee4aa1253d6dddd4144a14',
    ),
    'ggml-cpu-piledriver.dll': (
      source: 'ggml-cpu-piledriver.dll',
      bytes: 1415680,
      sha256:
          'c2c0d7dec960d3ff829bd49eecbc72109c4c5aa28634be8504230ec739444302',
    ),
    'ggml-cpu-sandybridge.dll': (
      source: 'ggml-cpu-sandybridge.dll',
      bytes: 1392128,
      sha256:
          'c647080f383e8490e66c70e5604ebe4517ebd372174d3e26c15ec30ef539eea6',
    ),
    'ggml-cpu-sapphirerapids.dll': (
      source: 'ggml-cpu-sapphirerapids.dll',
      bytes: 2040320,
      sha256:
          '3147baa7849d90c80f2f851be550699b145f69337be36234567fef8be7512073',
    ),
    'ggml-cpu-skylakex.dll': (
      source: 'ggml-cpu-skylakex.dll',
      bytes: 1775104,
      sha256:
          '9c98d2676a6bbbff73756d414b75a11a464abbe3ffdb8d2bebfb932462c1ba5e',
    ),
    'ggml-cpu-sse42.dll': (
      source: 'ggml-cpu-sse42.dll',
      bytes: 1014272,
      sha256:
          '173b300529eedea2816ecd7eb48c6f1f9a681a2b32609e6f1a0c648fd9894b0a',
    ),
    'ggml-cpu-x64.dll': (
      source: 'ggml-cpu-x64.dll',
      bytes: 1002496,
      sha256:
          '9c4de955026a5d936e01793585feb5f02ff7dfed66759a018b634963e71b89ee',
    ),
    'ggml-cpu-zen4.dll': (
      source: 'ggml-cpu-zen4.dll',
      bytes: 1771008,
      sha256:
          '1f3a993698ce05a357b72408609cfee938def680d7e841bdc87d9d046d80ef29',
    ),
    'ggml.dll': (
      source: 'ggml.dll',
      bytes: 78848,
      sha256:
          'e2d1ba94e5fb9b9b3264d96920f8d43410256a74afebf014091e04e940302fdf',
    ),
    'libomp.dll': (
      source: 'libomp.dll',
      bytes: 856064,
      sha256:
          '1e4222f195d84e7355109d778e751dfe3c085e42c947f7fe3d7853181329dd40',
    ),
    'llama-common.dll': (
      source: 'llama-common.dll',
      bytes: 8945152,
      sha256:
          'af5030a602a84d491ad1f72156ccbd9b656f907bade3892f34001b159c1bb9ce',
    ),
    'llama-completion-impl.dll': (
      source: 'llama-completion-impl.dll',
      bytes: 142848,
      sha256:
          'f2b28057eebfc255ee1e2e4338eaffa30a3505830201a1b830865dedc539ff20',
    ),
    'llama-completion.exe': (
      source: 'llama-completion.exe',
      bytes: 10240,
      sha256:
          '61e7dd838cb44475e10210452482c1a4a2c2d6a0687d33f565351cc0feaac278',
    ),
    'llama.dll': (
      source: 'llama.dll',
      bytes: 4684288,
      sha256:
          'ade7465256cd40484cd6ee576c0adb380e076b3a6c17ac56bdd56c7ff819559e',
    ),
  },
);

const linuxReviewManifest = LocalReviewManifest(
  'https://github.com/ggml-org/llama.cpp/releases/download/b13548/llama-b13548-bin-ubuntu-x64.tar.gz',
  24803066,
  'ea0c732567beda2c65be51c31c452db904b911b94f651e3f4c03e265969bb727',
  'llama-completion',
  {
    'LICENSE': (
      source: 'llama-b13548/LICENSE',
      bytes: 1078,
      sha256:
          '94f29bbed6a22c35b992c5c6ebf0e7c92f13b836b90f36f461c9cf2f0f1d010d',
    ),
    'libggml-base.so.1': (
      source: 'llama-b13548/libggml-base.so.1.3.0',
      bytes: 969144,
      sha256:
          '3ce02276d049c0746d7765d6faafab0674481ef72cf05578ae590af46ccdc539',
    ),
    'libggml-cpu-alderlake.so': (
      source: 'llama-b13548/libggml-cpu-alderlake.so',
      bytes: 1511264,
      sha256:
          '9e8a71604dfcb97b175411511a073d300c68b33113b56afe593529abf61c2207',
    ),
    'libggml-cpu-cannonlake.so': (
      source: 'llama-b13548/libggml-cpu-cannonlake.so',
      bytes: 1682256,
      sha256:
          '4a84196dcba4140e1ef542e0bd4bbbdff56aac51be2cd386b8d5c53bd9261a3d',
    ),
    'libggml-cpu-cascadelake.so': (
      source: 'llama-b13548/libggml-cpu-cascadelake.so',
      bytes: 1698344,
      sha256:
          'f9b7fab7fc5ddce1d694dbd14bf9450dc2570c6631c2d1b4fb5340ffb5bf25ef',
    ),
    'libggml-cpu-cooperlake.so': (
      source: 'llama-b13548/libggml-cpu-cooperlake.so',
      bytes: 1698416,
      sha256:
          '01b435c38f158176f2c3a06dcb1c35c9daa89f319aeb1973790bd9c55afdb2cf',
    ),
    'libggml-cpu-haswell.so': (
      source: 'llama-b13548/libggml-cpu-haswell.so',
      bytes: 1519248,
      sha256:
          '88af35e5682bad35af8e39fbba22ac25e156f634c6a7ca848bdf27c1557689af',
    ),
    'libggml-cpu-icelake.so': (
      source: 'llama-b13548/libggml-cpu-icelake.so',
      bytes: 1698344,
      sha256:
          'edd87ba079b7f374258d2edf0ba357402774fe6ea98b79a69751d8ded91030af',
    ),
    'libggml-cpu-ivybridge.so': (
      source: 'llama-b13548/libggml-cpu-ivybridge.so',
      bytes: 1455040,
      sha256:
          '0c92c36e291ec0d4a0d3dd5499e4a8054c0a12a05ad863dcbb7a376684ff1594',
    ),
    'libggml-cpu-piledriver.so': (
      source: 'llama-b13548/libggml-cpu-piledriver.so',
      bytes: 1450800,
      sha256:
          'c9845adde76e7b167181820b07edeab8823a7aa4518bda76fd849ce7e05069c8',
    ),
    'libggml-cpu-sandybridge.so': (
      source: 'llama-b13548/libggml-cpu-sandybridge.so',
      bytes: 1428272,
      sha256:
          '880b31a94d1cf4c5bdcc811251ee24048f20e172a09c8030a1c7bc8947ed4aff',
    ),
    'libggml-cpu-sapphirerapids.so': (
      source: 'llama-b13548/libggml-cpu-sapphirerapids.so',
      bytes: 1960656,
      sha256:
          'e1feb794317de3debdf2a15e06cc66304d4f2e8bab4819319044d510458bc7ba',
    ),
    'libggml-cpu-skylakex.so': (
      source: 'llama-b13548/libggml-cpu-skylakex.so',
      bytes: 1682256,
      sha256:
          '005cbf43a328bd4856e122bf910711c1628fbbc9273f8a70df7bc716d9d3f4fc',
    ),
    'libggml-cpu-sse42.so': (
      source: 'llama-b13548/libggml-cpu-sse42.so',
      bytes: 1035912,
      sha256:
          '7d89fed7c255ea65fbd48207f0305fbde010b8ad10c39afc84bf7d23a79f5660',
    ),
    'libggml-cpu-x64.so': (
      source: 'llama-b13548/libggml-cpu-x64.so',
      bytes: 1031896,
      sha256:
          '541589dde59e0846eaedf6f61696d8994b5fb0adb925b52eaf2773272e2a5642',
    ),
    'libggml-cpu-zen4.so': (
      source: 'llama-b13548/libggml-cpu-zen4.so',
      bytes: 1698416,
      sha256:
          '31f735b11643d9ec9e57f7485cb9d6965ecb5c5c8053ed3958b66afd6405800d',
    ),
    'libggml.so.1': (
      source: 'llama-b13548/libggml.so.1.3.0',
      bytes: 51040,
      sha256:
          '82d16a3d9bb1e29b6d909d70741651369dc0b14d9663e5c4365b2d46387a3972',
    ),
    'libllama-common.so.1': (
      source: 'llama-b13548/libllama-common.so.1.2.0',
      bytes: 7599088,
      sha256:
          '10c599d204f31ee36961487661ea803cb1a7bb57c73d30ea8ce7ecc65d3c0c49',
    ),
    'libllama-completion-impl.so': (
      source: 'llama-b13548/libllama-completion-impl.so',
      bytes: 150832,
      sha256:
          'a1522bde661f7dabbb8e6ef8b4a6aee6b22001a35a69e5245ffd46978eea6ea6',
    ),
    'libllama.so.1': (
      source: 'llama-b13548/libllama.so.1.2.0',
      bytes: 6386344,
      sha256:
          '1f02351b91a4a20bcf6d36e2d0ecee63224f9dc3ca14ce2a7a44f8b157e82dca',
    ),
    'llama-completion': (
      source: 'llama-b13548/llama-completion',
      bytes: 15968,
      sha256:
          '3b6bb9bc57d086af53a81d1a54bd1c1adc63b72a4cdc70811b2f5cf2c3d88a8a',
    ),
  },
);

const localReviewRunnerLicense = r'''MIT License

Copyright (c) 2023-2026 The ggml authors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
''';

final class LocalReviewException implements Exception {
  const LocalReviewException(this.code);
  final String code;
  String get message => switch (code) {
    'unsupported' => 'La revisione locale richiede Windows x64 o Linux x64.',
    'consent' => 'Conferma prima il download del modello e del motore.',
    'offline' =>
      'Download disabilitato. La revisione già installata funziona offline.',
    'network' => 'Download interrotto. Verifica la connessione e riprova.',
    'integrity' =>
      'I file locali sono incompleti o modificati. Reinstalla il motore.',
    'missing' => 'Installa il modello prima della revisione locale.',
    'busy' => 'È già in corso una revisione o una modifica del modello.',
    'cancelled' => 'Operazione annullata.',
    'timeout' => 'Tempo massimo superato.',
    'input' => 'Testo o formato della revisione fuori dai limiti.',
    'runtime' => 'Il motore locale non ha completato la revisione.',
    _ => 'Controlla lo spazio disponibile e i permessi di Oculum.',
  };
  @override
  String toString() => message;
}
