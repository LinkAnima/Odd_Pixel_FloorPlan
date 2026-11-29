const C=require('./.core.js');const a=require('assert');
const st=C.normalize({name:'L',grid:{w:6,h:6},floorHeight:3,
 parts:{w:{name:'W',w:1,d:1,color:'#aaaaaa',scene:'',props:[],material:'conc'},f:{name:'F',w:1,d:1,color:'#aaaaaa',scene:'',props:[],material:'gone'}},partOrder:['w','f'],
 materials:{conc:{name:'Concrete',color:'#999999',folder:'res://textures/conc',uvScale:0.5,mapping:'world'},metal:{name:'Metal',color:'#335577'}},materialOrder:['conc','metal'],
 floors:[[{part:'w',x:0,y:0,rot:0,props:{},material:'conc'},{part:'w',x:1,y:0,rot:0,props:{},material:'metal'},{part:'f',x:2,y:0,rot:0,props:{},material:'nope'}]]});
a.strictEqual(st.parts.f.material,'');
a.ok(!('material' in st.floors[0][0]));a.strictEqual(st.floors[0][1].material,'metal');a.ok(!('material' in st.floors[0][2]));
a.strictEqual(st.materials.metal.folder,'res://textures/metal');a.strictEqual(st.materials.metal.mapping,'world');
a.strictEqual(C.materialOf(st.floors[0][0],st.parts.w),'conc');a.strictEqual(C.materialOf(st.floors[0][1],st.parts.w),'metal');
const f=C.toFile(st);a.strictEqual(f.materials.conc.uv_scale,0.5);a.strictEqual(f.parts.w.material,'conc');
a.strictEqual(f.floors[0].pieces[1].material,'metal');a.ok(!('material' in f.floors[0].pieces[0]));
const b=C.fromFile(JSON.parse(JSON.stringify(f)));a.deepStrictEqual(b.materials,st.materials);a.deepStrictEqual(b.floors,st.floors);
// v2 file without materials
const v2={format:'floorplan-level',version:2,grid:{width:4,height:4},parts:{t:{size:[1,1],props:[]}},floors:[{index:0,pieces:[{part:'t',x:0,y:0,rot:0}]}]};
const l=C.fromFile(v2);a.deepStrictEqual(l.materials,{});a.strictEqual(l.parts.t.material,'');
console.log('materials ok');
