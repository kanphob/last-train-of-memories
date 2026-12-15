// Project-authored technical fixture, not character art. Node is needed only to regenerate.
import {writeFileSync} from 'node:fs';
const parts = [], views = [], accessors = [];
function data(values, type, width, componentType = 5126, extras = {}) {
  const buffer = Buffer.alloc(values.length * width);
  values.forEach((v, i) => width === 4 ? buffer.writeFloatLE(v, i * width) : buffer.writeUInt16LE(v, i * width));
  const offset = parts.reduce((n, b) => n + b.length, 0);
  views.push({buffer: 0, byteOffset: offset, byteLength: buffer.length});
  parts.push(buffer);
  if(buffer.length % 4) parts.push(Buffer.alloc(4 - buffer.length % 4));
  accessors.push({bufferView: views.length - 1, componentType, count: values.length / ({SCALAR:1,VEC3:3,VEC4:4,MAT4:16}[type]), type, ...extras});
  return accessors.length - 1;
}
const position = data([0,0,0, 0.2,0,0, 0,0.2,0], 'VEC3', 4, 5126, {min:[0,0,0], max:[0.2,0.2,0]});
const joints = data(Array(12).fill(0), 'VEC4', 2, 5123);
const weights = data([1,0,0,0, 1,0,0,0, 1,0,0,0], 'VEC4', 4);
const inverse = data([1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1], 'MAT4', 4);
const times = data([0,0.5,1], 'SCALAR', 4, 5126, {min:[0],max:[1]});
const movement = data([0,0,0, 0,0.1,0, 0,0,0], 'VEC3', 4);
const bin = Buffer.concat(parts);
const gltf = {
  asset:{version:'2.0',generator:'Last Train project-authored integration fixture'},
  scene:0, scenes:[{nodes:[0]}],
  nodes:[{name:'FixtureRoot',children:[1,2]}, {name:'Hips'}, {name:'Surfaces',mesh:0,skin:0}],
  skins:[{joints:[1],inverseBindMatrices:inverse,skeleton:1}],
  meshes:[{primitives:[0,1,2].map(material => ({attributes:{POSITION:position,JOINTS_0:joints,WEIGHTS_0:weights},material}))}],
  materials:['Skin','Hair','Cloth'].map(name=>({name})),
  animations:['Idle','Walk','Run','Jump','Interact'].map(name=>({name,samplers:[{input:times,output:movement,interpolation:'LINEAR'}],channels:[{sampler:0,target:{node:1,path:'translation'}}]})),
  buffers:[{byteLength:bin.length}],bufferViews:views,accessors
};
let json = Buffer.from(JSON.stringify(gltf));
json = Buffer.concat([json, Buffer.alloc((4-json.length%4)%4,32)]);
const header = Buffer.alloc(12); header.writeUInt32LE(0x46546c67); header.writeUInt32LE(2,4); header.writeUInt32LE(12+8+json.length+8+bin.length,8);
const chunk = (b,type) => {const h=Buffer.alloc(8);h.writeUInt32LE(b.length);h.writeUInt32LE(type,4);return Buffer.concat([h,b]);};
writeFileSync(new URL('./animated_skin.glb',import.meta.url),Buffer.concat([header,chunk(json,0x4e4f534a),chunk(bin,0x004e4942)]));
