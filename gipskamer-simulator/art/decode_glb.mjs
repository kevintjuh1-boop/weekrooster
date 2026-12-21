import {NodeIO} from '@gltf-transform/core'; import {ALL_EXTENSIONS} from '@gltf-transform/extensions'; import {dequantize} from '@gltf-transform/functions'; import {MeshoptDecoder} from 'meshoptimizer';
await MeshoptDecoder.ready; const io=new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'meshopt.decoder':MeshoptDecoder});
const [,,i,o]=process.argv; const d=await io.read(i); await d.transform(dequantize());
for(const e of d.getRoot().listExtensionsUsed()) if(/meshopt|quant/.test(e.extensionName)) e.dispose(); await io.write(o,d); console.log(o);
