import {drawFrame,fonts,canvas,R} from './engine.js';
import {scenes,init} from './film.js';
await fonts();await init();
const g=R.getContext(),px=new Uint8Array(4);
window.frame=(f,o)=>{const t=performance.now();drawFrame(scenes,f,o);const d=canvas.toDataURL('image/jpeg',.975);return [d.slice(23),performance.now()-t]};
window.sceneList=scenes.map(s=>[s.name,s.a,s.b]);window.ok=1;
