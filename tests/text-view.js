// Run with node --test tests/text-view.js. No network, browser or WebGL required.
const {test} = require("node:test");
const assert = require("node:assert/strict");
const vm = require("node:vm");
const fs = require("node:fs");
const html = fs.readFileSync("web/index.html", "utf8");
const data = JSON.parse(fs.readFileSync("web/data/cities.json"));

function element(){
  const classes = new Set();
  return {
    children: [], value: "", style: {}, textContent: "",
    querySelectorAll(){ return this.children; },
    classList: {add: c=>classes.add(c), contains: c=>classes.has(c), toggle(){}},
    setAttribute(name, value){ this[name]=value; },
    appendChild(child){ this.children.push(child); },
    replaceChildren(){ this.children=[]; },
    click(){ this.onclick(); },
    select(value){ this.value=value; this.onchange(); }
  };
}

async function openPage(mode, response={ok:true, json:async()=>data}){
  const nodes = Object.fromEntries([...html.matchAll(/ id="([^"]+)"/g)].map(m=>[m[1],element()]));
  for(const m of html.matchAll(/ id="([^"]+)"[^>]* hidden/g)) nodes[m[1]].hidden=true;
  const document = {body:element(), documentElement:element(), createElement:element, getElementById:id=>nodes[id]};
  const window = {addEventListener(){}};
  const calls = [];
  const sandbox = {document, window, fetch:async url=>{calls.push(url); return response;}};
  if (mode!=="missing") sandbox.maplibregl = {
    Map:class {
      constructor(){ if(mode==="throws") throw Error("WebGL unavailable"); }
      addControl(){}
      on(event){calls.push(event);}
    },
    NavigationControl:class {}
  };
  vm.runInNewContext(html.split("<script>")[1].split("</script>")[0],sandbox);
  await new Promise(resolve=>setImmediate(resolve));
  return {nodes,document,calls};
}

test("map available: register map handlers without starting a second data load", async()=>{
  const {document,calls}=await openPage("healthy");
  assert.deepEqual(calls,["moveend","load"]);
  assert(!document.body.classList.contains("text-view"));
});

for(const mode of ["missing","throws"]) test(mode+" map: bilingual text controls",async()=>{
  const {nodes:n,document,calls}=await openPage(mode);
  assert.deepEqual(calls,["data/cities.json"]);
  assert(document.body.classList.contains("text-view"));
  assert.match(n["text-status"].textContent,/WebGL/);
  assert(!n["text-panel"].hidden && !n["text-status"].hidden && !n.findcity.hidden);
  assert.match(html,/<a id="text-method" href="methodology.html"/);
  assert.equal(n.findcity.children[0].children.length,7);
  assert.equal(n.findcity.children[1].children.length,3);
  for(const c of data.cities){
    n.findcity.select("c:"+c.id);
    assert.equal(n.month.children.length,c.lapse.length);
    for(const [i,f] of c.lapse.entries()){
      assert.equal(n.month.children[i].textContent,f.date);
      n.month.select(String(i));
      assert(n["text-frame"].textContent.includes(f.date));
      assert(n["text-frame"].textContent.includes(Math.abs(f.cum_mm)+" mm"));
    }
  }
  n.findcity.select("c:cebu-mandaue");
  assert.match(n["text-rate"].textContent,/10\.1 mm\/yr.*Compared/);
  assert.equal(n.month.children.length,8);
  assert.match(n["text-frame"].textContent,/2016-01 → 2025-10.*101 mm down/);
  n.month.select("0");
  assert.match(n["text-frame"].textContent,/2016-01.*0 mm vs area median/);
  n.month.select("3");
  n.tl.click();
  assert.match(n["text-frame"].textContent,/2020-04.*39 mm pababa/);
  assert.equal(n["text-method"].textContent,"Metodolohiya at datos");
  assert.equal(n.month.value,"3");
  n.en.click();
  for(const x of data.coherence_limited){
    n.findcity.select("l:"+x.id);
    assert.match(n["text-rate"].textContent,/Coherence-limited/);
    assert(!n["text-rate"].textContent.includes("mm"));
    assert.equal(n["text-frame"].textContent,"");
    assert(n["month-row"].hidden);
  }
  n.findcity.select("c:tacloban");
  assert.match(n["text-rate"].textContent,/Provisional/);
  assert(!n["month-row"].hidden);
  n.findcity.select("c:dagupan");
  assert.match(n["text-rate"].textContent,/Measured/);
});

test("failed or invalid data: retain language and methodology, hide selectors",async()=>{
  for(const response of [{ok:false},{ok:true,json:async()=>({cities:[]})},{ok:true,json:async()=>{throw Error()}}]){
    const {nodes:n}=await openPage("missing",response);
    assert.match(n["text-status"].textContent,/could not load/i);
    assert(n.findcity.hidden && n["month-row"].hidden);
    n.tl.click();
    assert.match(n["text-status"].textContent,/datos/);
    assert(n["text-method"].textContent);
  }
});
