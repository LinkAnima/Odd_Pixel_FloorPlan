const C=require('./.core.js');const a=require('assert');
const parts={d:{name:'Door',w:1,d:1,color:'#aaaaaa',scene:'',props:[{key:'opens',type:'choice',options:['in','out'],default:'in'},{key:'count',type:'number',default:1},{key:'on',type:'bool',default:true}]}};
const st=C.normalize({name:'L',grid:{w:5,h:5},floorHeight:3,parts,partOrder:['d'],floors:[[{part:'d',x:0,y:0,rot:0,props:{opens:'out',count:'3',on:true,bogus:1}},{part:'d',x:1,y:0,rot:0,props:{opens:'nope'}}]]});
a.deepStrictEqual(st.floors[0][0].props,{opens:'out',count:3});
a.deepStrictEqual(st.floors[0][1].props,{});
const f=C.toFile(st);a.deepStrictEqual(f.floors[0].pieces[0].props,{opens:'out',count:3});a.ok(!('props' in f.floors[0].pieces[1]));
a.deepStrictEqual(f.parts.d.props[0].options,['in','out']);
const b=C.fromFile(JSON.parse(JSON.stringify(f)));a.deepStrictEqual(b.floors[0][0].props,{opens:'out',count:3});
a.deepStrictEqual(C.resolveProps(b.floors[0][1],b.parts.d),{opens:'in',count:1,on:true});
// v1 file without props still loads
const v1={format:'floorplan-level',version:1,grid:{width:4,height:4},parts:{t:{size:[1,1]}},floors:[{index:0,pieces:[{part:'t',x:0,y:0,rot:0}]}]};
const l1=C.fromFile(v1);a.deepStrictEqual(l1.parts.t.props,[]);a.deepStrictEqual(l1.floors[0][0].props,{});
a.strictEqual(C.cleanProp({key:'Bad',type:'string'}),null);
console.log('props ok');
