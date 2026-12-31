#!/bin/zsh
# Behavioral e2e for the sinkmap.ph web map (158 checks) via agent-browser.
# Drives the real map and asserts loading, the sink-lapse slider/play, the flood
# overlays, exposure, place cards, the surprising-findings panel (acceleration /
# tilt / compound-exposure layers + callouts), the story rail (preview/commit/walk/
# minimize), find-your-city, the colorblind-safe accel ramp, and i18n against
# window.__diag / window.map / DOM.
#   make serve &              # Range-capable server on :8788
#   tests/e2e.sh              # or: tests/e2e.sh https://sinkmap-ph.vercel.app
set -u
BASE=${1:-http://localhost:8788}
pass=0; fail=0; fails=()

ev(){ agent-browser eval "$1" 2>/dev/null | grep -vE '^$' | tail -1 | tr -d '"' | tr -d ' '; }
chk(){ # name  js  expected(default true)
  local name="$1" js="$2" exp="${3:-true}" got
  got=$(ev "$js")
  if [ "$got" = "$exp" ]; then pass=$((pass+1)); printf 'PASS %s\n' "$name"
  else fail=$((fail+1)); fails+=("$name (got '$got' want '$exp')"); printf 'FAIL %s (got %s want %s)\n' "$name" "$got" "$exp"; fi
}
http(){ # name url expected-code
  local name="$1" code; code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/$2")
  if [ "$code" = "$3" ]; then pass=$((pass+1)); printf 'PASS %s\n' "$name"
  else fail=$((fail+1)); fails+=("$name ($code)"); printf 'FAIL %s (%s)\n' "$name" "$code"; fi
}

agent-browser network requests --clear >/dev/null 2>&1  # the log outlives a run
agent-browser open "$BASE" >/dev/null 2>&1
for i in {1..30}; do [ "$(ev 'window.__diag&&window.__diag.ready')" = "true" ] && break; agent-browser wait 500 >/dev/null 2>&1; done

# --- load + diagnostics ---
chk ready "window.__diag.ready"
chk cities_7 "window.__diag.cities===7"
chk layers_7 "window.__diag.layers===7"
chk floods_3 "window.__diag.floods===3"
chk mode_init_rate "window.__diag.mode==='v'"

# --- assets reachable (no 404) ---
http asset_cities "data/cities.json" 200
http asset_velocity "data/velocity/metro-manila.png" 200
http asset_lapse0 "data/lapse/metro-manila/00.png" 200
http asset_lapse7 "data/lapse/metro-manila/07.png" 200
http asset_flood "data/flood-extent/carina-habagat-2024.png" 200
http asset_exposure "data/exposure/metro-manila.geojson" 200
http asset_methodology "methodology.html" 200
http asset_dagupan "data/velocity/dagupan.png" 200
http asset_bacolod "data/velocity/bacolod.png" 200
http asset_tacloban "data/velocity/tacloban.png" 200
http asset_share_picture "og-card.png" 200

# --- map layers present ---
# the map places its labels a moment after the last tile, so the wait includes them
for i in {1..30}; do [ "$(ev "window.__diag.base==='ok'&&map.areTilesLoaded()&&map.queryRenderedFeatures({layers:['label_city','label_country_1']}).length>0")" = "true" ] && break; agent-browser wait 500 >/dev/null 2>&1; done
chk basemap "window.__diag.base" ok
chk basemap_draws_sea "map.queryRenderedFeatures({layers:['water']}).length>0"
chk basemap_draws_labels "map.queryRenderedFeatures({layers:['label_city','label_city_capital','label_town','label_country_1','label_country_2','label_country_3']}).length>0"
chk basemap_credit "['OpenFreeMap','OpenMapTiles','OpenStreetMap'].every(function(n){return document.querySelector('.maplibregl-ctrl-attrib').textContent.indexOf(n)>=0})"
# on a phone the credit must show too: nothing covers it, with the rail open or closed
CREDIT="(function(){var r=document.querySelector('.maplibregl-ctrl-attrib-inner').getBoundingClientRect(),e=document.elementFromPoint(r.left+r.width/2,r.top+r.height/2);return r.width>0&&!!e&&!!e.closest('.maplibregl-ctrl-attrib')})()"
agent-browser set viewport 390 844 >/dev/null 2>&1; agent-browser wait 400 >/dev/null 2>&1
chk phone_credit_rail_open "$CREDIT"
ev "document.getElementById('rail-min').click()" >/dev/null
chk phone_credit_rail_closed "$CREDIT"
ev "document.getElementById('rail-open').click()" >/dev/null
agent-browser set viewport 1280 720 >/dev/null 2>&1; agent-browser wait 400 >/dev/null 2>&1
# the data layers stay on top of the base map, in this order
chk data_layers_on_top "map.getStyle().layers.map(function(l){return l.id}).slice(-18).join()" "v-metro-manila,e-metro-manila,v-cebu-mandaue,e-cebu-mandaue,v-iloilo,e-iloilo,v-dagupan,v-bacolod,v-tacloban,v-cavite-coast,f-carina-habagat-2024,f-kristine-trami-2024,f-monsoon-2025,fl-accel,fl-tilt,fl-accel-dagupan,fl-tilt-dagupan,fl-compound"
chk no_data_layer_below "map.getStyle().layers.slice(0,-18).every(function(l){return !/^(v|e|f|fl)-/.test(l.id)})"
chk v_mm "!!map.getLayer('v-metro-manila')"
chk v_cebu "!!map.getLayer('v-cebu-mandaue')"
chk v_iloilo "!!map.getLayer('v-iloilo')"
chk v_dagupan "!!map.getLayer('v-dagupan')"
chk v_bacolod "!!map.getLayer('v-bacolod')"
chk v_tacloban "!!map.getLayer('v-tacloban')"
chk glow_mm "!!map.getLayer('e-metro-manila')"
chk flood_layer "!!map.getLayer('f-carina-habagat-2024')"
chk flood_hidden_init "map.getLayoutProperty('f-carina-habagat-2024','visibility')" none

# --- markers + place cards (6 cities + legazpi/davao coherence-limited = 8 pins) ---
chk markers_10 "document.querySelectorAll('.pin').length===10"
chk mm_card_opens "(function(){document.querySelectorAll('.pin')[0].click();return document.getElementById('card').style.display})()" block
chk mm_rate_72 "document.getElementById('cd-rate').innerText.indexOf('72')>=0"
chk mm_anchor_109 "document.getElementById('cd-body').innerText.indexOf('109')>=0"
chk mm_flood_41 "document.getElementById('cd-body').innerText.indexOf('41')>=0"
chk mm_exposure "document.getElementById('cd-body').innerText.toLowerCase().indexOf('building')>=0"
chk cebu_card "(function(){document.querySelectorAll('.pin')[1].click();return document.getElementById('cd-body').innerText.toLowerCase().indexOf('reclamation')>=0})()"
chk iloilo_card "(function(){document.querySelectorAll('.pin')[2].click();return document.getElementById('cd-rate').innerText.indexOf('10')>=0})()"
# new scale-out cities (anchor-free, coverage-gated; Dagupan ~20 mm/yr, Tacloban marginal)
chk dagupan_rate_20 "(function(){document.querySelectorAll('.pin')[3].click();return document.getElementById('cd-rate').innerText.indexOf('20')>=0})()"
chk dagupan_measured "document.getElementById('cd-body').innerText.toLowerCase().indexOf('measured')>=0"
chk dagupan_no_study "document.getElementById('cd-body').innerText.toLowerCase().search(/aslan|sulapas/)<0"
chk tacloban_marginal "(function(){document.querySelectorAll('.pin')[5].click();return document.getElementById('cd-body').innerText.toLowerCase().indexOf('provisional')>=0})()"
chk cavite_measured "(function(){document.querySelectorAll('.pin')[6].click();return document.getElementById('cd-body').innerText.toLowerCase().indexOf('measured')>=0})()"
chk limited_card "(function(){document.querySelectorAll('.pin')[7].click();return document.getElementById('cd-body').innerText.toLowerCase().indexOf('coherence')>=0})()"

# --- sink-lapse: load + play ---
chk sink_enter "(function(){document.getElementById('mode-l').click();return window.__diag.mode==='l'})()"
chk sink_starts_2016 "window.__diag.frame===0"
chk sink_overlay_swapped "window.__diag.overlay['metro-manila'].indexOf('lapse')>=0"
chk sink_ctl_visible "document.getElementById('lapse-ctl').style.display" block
chk slider_swaps_frame "(function(){var s=document.getElementById('slider');s.value=3;s.dispatchEvent(new Event('input'));return window.__diag.overlay['metro-manila'].indexOf('/03.png')>=0})()"
# the number belongs to the city on screen, never to the first city in the file
# (Legazpi's card is open here, and Legazpi has no measurement)
at(){ # slider step  what to do first  -> the readout
  echo "(function(){var s=document.getElementById('slider');s.value=$1;s.dispatchEvent(new Event('input'));$2;return document.getElementById('frame-date').innerText})()"
}
chk readout_unmeasured_place "$(at 7 '')" "2025-10·Nodata"
ev "document.querySelectorAll('.pin')[0].click()" >/dev/null
# Exercise the actual label with a temporary selection, without modifying the registry.
chk readout_signed_and_missing "(function(){
  const saved=PICKED, label=document.getElementById('frame-date');
  try {
    return [12,-12,0,null,undefined,NaN,Infinity,'12'].map(mm=>{
      const lapse=CITIES[0].lapse.slice();
      lapse[7]={...lapse[7],cum_mm:mm};
      PICKED={...CITIES[0],lapse};
      updateFrameLabel();
      return label.innerText.split('Hotspot median: ')[1];
    }).join('|');
  } finally { PICKED=saved; updateFrameLabel(); }
})()" "12mmupvsareamedian|12mmdownvsareamedian|0mmvsareamedian|Nodata|Nodata|Nodata|Nodata|Nodata"
chk readout_cebu_101 "$(at 7 "document.querySelectorAll('.pin')[1].click()")" "2016-01→2025-10·Cebu/Mandaue·Hotspotmedian:101mmdownvsareamedian"
chk readout_dagupan_151 "$(at 7 "document.querySelectorAll('.pin')[3].click()")" "2016-01→2025-10·Dagupan/Pangasinan·Hotspotmedian:151mmdownvsareamedian"
chk readout_all_7_own_values "CITIES.map(function(c,i){document.querySelectorAll('.pin')[i].click();return document.getElementById('frame-date').innerText==='2016-01 → 2025-10 · '+NAMES[c.id]+' · Hotspot median: '+(-c.lapse[7].cum_mm)+' mm down vs area median'}).join()" "true,true,true,true,true,true,true"
chk readout_near_cebu "$(at 7 "document.getElementById('cd-close').click();map.jumpTo({center:[123.9,10.3],zoom:11})")" "2016-01→2025-10·Cebu/Mandaue·Hotspotmedian:101mmdownvsareamedian"
chk readout_near_bacolod "$(at 7 "map.jumpTo({center:[122.9,10.68],zoom:10})")" "2016-01→2025-10·Bacolod/Negros·Hotspotmedian:92mmdownvsareamedian"
chk readout_near_no_city "$(at 7 "map.jumpTo({center:[118.7,9.8],zoom:9})").slice(0,7)+/ mm/.test(document.getElementById('frame-date').innerText)" 2025-10false
chk readout_country "$(at 7 "map.jumpTo({center:[121.6,13.2],zoom:5.4})")" "2025-10·Selectacityforhotspotmotion"
chk readout_country_tl "$(at 7 "document.getElementById('tl').click()")" "2025-10·Pumilinglungsodparamakitaanggalawsasonangpaglubog"
chk readout_cebu_tl "$(at 7 "map.jumpTo({center:[123.9,10.3],zoom:11})")" "2016-01→2025-10·Cebu/Mandaue·Mediansasonangpaglubog:101mmpababakumparasamediannglugar"
# on a phone the longest name must fit beside the legend and leave the map credit in view
agent-browser set viewport 390 844 >/dev/null 2>&1; agent-browser wait 400 >/dev/null 2>&1
ev "map.jumpTo({center:[120.95,14.46],zoom:11})" >/dev/null
chk readout_phone_fits "(function(){var m=document.getElementById('modebar').getBoundingClientRect(),l=document.getElementById('legend').getBoundingClientRect(),f=document.getElementById('frame-date');return f.innerText.indexOf('Cavite')>0&&m.right<=l.left&&f.scrollWidth<=f.clientWidth})()"
chk readout_phone_credit "$CREDIT"
agent-browser set viewport 1280 720 >/dev/null 2>&1; agent-browser wait 400 >/dev/null 2>&1
ev "$(at 3 "document.getElementById('en').click()")" >/dev/null
chk glow_hidden_in_sink "map.getLayoutProperty('e-metro-manila','visibility')" none
chk play_starts "(function(){document.getElementById('play').click();return window.__diag.playing})()"
agent-browser wait 2200 >/dev/null 2>&1
chk play_advances "window.__diag.frame>0"
chk play_stops "(function(){document.getElementById('play').click();return window.__diag.playing})()" false
chk rate_restores "(function(){document.getElementById('mode-v').click();return window.__diag.overlay['metro-manila'].indexOf('velocity')>=0})()"
chk glow_restored "map.getLayoutProperty('e-metro-manila','visibility')" visible

# --- flood overlay toggle ---
chk flood_on "(function(){var c=document.querySelectorAll('#flood-toggles input')[0];if(!c.checked)c.click();return map.getLayoutProperty('f-carina-habagat-2024','visibility')})()" visible
chk flood_off "(function(){var c=document.querySelectorAll('#flood-toggles input')[0];if(c.checked)c.click();return map.getLayoutProperty('f-carina-habagat-2024','visibility')})()" none

# --- surprising-findings panel + analysis layers ---
http asset_findings "data/findings.json" 200
http asset_accel "data/accel/metro-manila.png" 200
http asset_tilt "data/tilt/metro-manila.png" 200
http asset_compound "data/exposure/metro-manila-flood.geojson" 200
http asset_accel_dagupan "data/accel/dagupan.png" 200
chk findings_10 "window.__diag.findings===10"
chk finding_layers_4 "window.__diag.findingLayers===4"
chk fl_accel "!!map.getLayer('fl-accel')"
chk fl_tilt "!!map.getLayer('fl-tilt')"
chk fl_compound "!!map.getLayer('fl-compound')"
chk fl_accel_dagupan "!!map.getLayer('fl-accel-dagupan')"
chk fl_accel_hidden_init "map.getLayoutProperty('fl-accel','visibility')" none
chk drawer_opens "(function(){document.getElementById('fopen').click();return document.getElementById('findings').classList.contains('open')})()"
chk cards_10 "document.querySelectorAll('#flist .fcard').length===10"
# each finding leads with a location dateline (news-headline format)
chk dateline_location "document.querySelectorAll('#flist .fcard')[0].querySelector('.ftag').innerText.toLowerCase().indexOf('metro manila')>=0"
# computed-value regression pins (update with the data, never loosen)
chk accel_stat_294 "document.querySelectorAll('#flist .fcard')[0].querySelector('.fstat').innerText.indexOf('294')>=0"
chk compound_stat_46 "document.querySelectorAll('#flist .fcard')[1].querySelector('.fstat').innerText.indexOf('46')>=0"
chk footprint_stat_228 "document.querySelectorAll('#flist .fcard')[2].querySelector('.fstat').innerText.indexOf('228')>=0"
chk muni_san_miguel "document.querySelectorAll('#flist .fcard')[3].querySelector('.fstat').innerText.indexOf('San Miguel')>=0"
chk seavsland_72 "document.querySelectorAll('#flist .fcard')[6].querySelector('.fstat').innerText.indexOf('72')>=0"
chk r4_dagupan_35 "document.querySelectorAll('#flist .fcard')[7].querySelector('.fstat').innerText.indexOf('35')>=0"
chk r4_regime_10x "document.querySelectorAll('#flist .fcard')[8].querySelector('.fstat').innerText.indexOf('10')>=0"
chk r4_deceleration "document.querySelectorAll('#flist .fcard')[9].querySelector('.fstat').innerText.toLowerCase().indexOf('slowed')>=0"
# plain-English blurb is surfaced in the list (not hidden behind a click), and the
# accel copy names the new colorblind-safe colors (orange/purple), not the old red/green
chk blurb_surfaced "document.querySelectorAll('#flist .fcard')[0].querySelector('.fblurb').offsetHeight>0"
chk accel_blurb_orange "document.querySelectorAll('#flist .fcard')[0].querySelector('.fblurb').innerText.toLowerCase().indexOf('orange')>=0"
chk accel_blurb_no_redgreen "document.querySelectorAll('#flist .fcard')[0].querySelector('.fblurb').innerText.toLowerCase().indexOf('red is speeding')<0"
# select / switch / toggle behavior
chk accel_select "(function(){document.querySelectorAll('#flist .fcard')[0].click();return window.__diag.activeFinding})()" acceleration
chk accel_layer_on "map.getLayoutProperty('fl-accel','visibility')" visible
chk accel_callouts_2 "window.__diag.callouts===2"
chk callout_dom_2 "document.querySelectorAll('.callout').length===2"
chk tilt_select "(function(){document.querySelectorAll('#flist .fcard')[5].click();return map.getLayoutProperty('fl-tilt','visibility')})()" visible
chk accel_off_on_switch "map.getLayoutProperty('fl-accel','visibility')" none
chk tilt_no_callouts "window.__diag.callouts===0"
chk compound_select "(function(){document.querySelectorAll('#flist .fcard')[1].click();return map.getLayoutProperty('fl-compound','visibility')})()" visible
chk compound_toggle_off "(function(){document.querySelectorAll('#flist .fcard')[1].click();return window.__diag.activeFinding})()" null
chk compound_hidden_off "map.getLayoutProperty('fl-compound','visibility')" none
chk muni_callout_1 "(function(){document.querySelectorAll('#flist .fcard')[3].click();return document.querySelectorAll('.callout').length})()" 1
chk lapse_clears_finding "(function(){document.querySelectorAll('#flist .fcard')[0].click();document.getElementById('mode-l').click();return window.__diag.activeFinding})()" null
chk lapse_hides_finding_layer "map.getLayoutProperty('fl-accel','visibility')" none
chk back_to_rate "(function(){document.getElementById('mode-v').click();return window.__diag.mode})()" v
chk dagupan_finding_layer "(function(){document.querySelectorAll('#flist .fcard')[7].click();return map.getLayoutProperty('fl-accel-dagupan','visibility')})()" visible
# language toggles the headline (the dateline tag is a place name, same in both)
chk findings_tl "(function(){document.getElementById('ftl').click();return document.querySelector('#flist .fcard h3').innerText.toLowerCase().indexOf('rurok')>=0})()"
chk findings_en "(function(){document.getElementById('fen').click();return document.querySelector('#flist .fcard h3').innerText.toLowerCase().indexOf('peak')>=0})()"
chk drawer_closes "(function(){document.getElementById('fclose').click();return document.getElementById('findings').classList.contains('open')})()" false

# --- i18n ---
chk lang_tl "(function(){document.getElementById('tl').click();return document.getElementById('t-sub').innerText.toLowerCase().indexOf('lupa')>=0})()"
chk lang_en "(function(){document.getElementById('en').click();return document.getElementById('t-sub').innerText.toLowerCase().indexOf('ground')>=0})()"

# --- base map source: CARTO prints "API KEY REQUIRED" on its free tiles since September 2026 ---
# (the first check proves that the request log works, so that the zero in the second one means something)
seen(){ agent-browser network requests --filter "$1" 2>/dev/null | grep -c "$1"; }
num(){ # name  got  test  want
  if [ "$2" "$3" "$4" ]; then pass=$((pass+1)); printf 'PASS %s\n' "$1"
  else fail=$((fail+1)); fails+=("$1 (got $2 want $3 $4)"); printf 'FAIL %s (got %s want %s %s)\n' "$1" "$2" "$3" "$4"; fi
}
num requests_openfreemap "$(seen tiles.openfreemap.org)" -gt 0
num requests_no_cartocdn "$(seen cartocdn)" -eq 0
num page_no_cartocdn "$(curl -s "$BASE/" | grep -c cartocdn)" -eq 0

# --- story rail + find-your-city (fresh load for a clean rail initial state) ---
agent-browser open "$BASE" >/dev/null 2>&1
for i in {1..30}; do [ "$(ev 'window.__diag&&window.__diag.ready')" = "true" ] && break; agent-browser wait 500 >/dev/null 2>&1; done
chk rail_open_init "window.__diag.railOpen"
chk rail_index_0 "window.__diag.railIndex===0"
chk rail_dateline "document.querySelector('#rail .r-tag').innerText.toLowerCase().indexOf('metro manila')>=0"
chk rail_card_accel "document.querySelector('#rail .r-title').innerText.toLowerCase().indexOf('peak')>=0"
chk rail_blurb_present "document.querySelector('#rail .r-blurb').innerText.length>40"
# stepping is preview-only until the user commits (calm: no surprise camera motion on load)
chk rail_next_preview "(function(){document.getElementById('rail-next').click();return window.__diag.railIndex})()" 1
chk rail_preview_no_layer "map.getLayoutProperty('fl-compound','visibility')" none
chk rail_preview_no_active "window.__diag.activeFinding" null
# tapping the card commits the current finding to the map (fly + layer)
chk rail_show_commits "(function(){document.getElementById('rail-card').click();return window.__diag.activeFinding})()" compound
chk rail_show_layer_on "map.getLayoutProperty('fl-compound','visibility')" visible
# once a walk is underway, next drives the map (compound -> footprint)
chk rail_walk_follows "(function(){document.getElementById('rail-next').click();return window.__diag.activeFinding})()" footprint
chk rail_min "(function(){document.getElementById('rail-min').click();return window.__diag.railOpen})()" false
chk rail_reopen_tab "document.getElementById('rail-open').classList.contains('show')"
chk rail_reopen "(function(){document.getElementById('rail-open').click();return window.__diag.railOpen})()" true
chk rail_disc_visible "document.getElementById('t-disc').innerText.toLowerCase().indexOf('forecast')>=0"
# colorblind-safe accel ramp: PuOr orange (speeding up) present, old red/green green gone
chk accel_ramp_cbsafe "document.querySelector('#rail .r-ramp').style.background.indexOf('127, 59, 8')>=0"
chk accel_ramp_no_green "document.querySelector('#rail .r-ramp').style.background.indexOf('26, 152, 80')<0"
chk findcity_opts "document.querySelectorAll('#findcity option').length===11"
chk findcity_groups "document.querySelectorAll('#findcity optgroup').length===2"
chk findcity_measured "(function(){var s=document.getElementById('findcity');s.value='c:dagupan';s.dispatchEvent(new Event('change'));return document.getElementById('cd-name').innerText.indexOf('Dagupan')>=0})()"
chk findcity_limited "(function(){document.getElementById('cd-close').click();var s=document.getElementById('findcity');s.value='l:legazpi';s.dispatchEvent(new Event('change'));return document.getElementById('cd-body').innerText.toLowerCase().indexOf('coherence')>=0})()"
chk findcity_reset "document.getElementById('findcity').value===''"

# --- resilience: if findings.json fails, show a fallback message, never a silent blank ---
# (the original empty-panel bug: the text render was trapped in the same try as the map
#  layer setup, so any failure blanked both the drawer and the rail)
agent-browser network route '**/findings.json' --abort >/dev/null 2>&1
agent-browser open "$BASE" >/dev/null 2>&1
for i in {1..40}; do [ "$(ev 'window.__diag&&window.__diag.ready')" = "true" ] && break; agent-browser wait 300 >/dev/null 2>&1; done
agent-browser wait 1600 >/dev/null 2>&1
chk findings_error_flag "window.__diag.findingsError"
chk fail_fallback_drawer "(function(){document.getElementById('fopen').click();return document.getElementById('flist').innerText.toLowerCase().indexOf('reload')>=0})()"
chk fail_fallback_rail "document.querySelector('#rail .r-title').innerText.toLowerCase().indexOf('reload')>=0"
agent-browser network unroute '**/findings.json' >/dev/null 2>&1

# --- resilience: the data and the panel must work without the base map ---
agent-browser network route '**/tiles.openfreemap.org/**' --abort >/dev/null 2>&1
agent-browser open "$BASE" >/dev/null 2>&1
for i in {1..40}; do [ "$(ev 'window.__diag&&window.__diag.ready')" = "true" ] && break; agent-browser wait 300 >/dev/null 2>&1; done
chk base_fail_flag "window.__diag.base" failed
chk base_fail_no_sea "!map.getLayer('water')"
chk base_fail_data "[__diag.cities,__diag.layers,__diag.floods,__diag.findingLayers].join()" "7,7,3,4"
chk base_fail_data_loaded "map.isSourceLoaded('v-metro-manila')"
chk base_fail_markers "document.querySelectorAll('.pin').length===10"
chk base_fail_finding "(function(){document.querySelectorAll('#flist .fcard')[0].click();return map.getLayoutProperty('fl-accel','visibility')})()" visible
chk base_fail_callouts "document.querySelectorAll('.callout').length===2"
chk base_fail_sink "(function(){document.getElementById('mode-l').click();return window.__diag.overlay['metro-manila'].indexOf('lapse')>=0})()"
agent-browser network unroute '**/tiles.openfreemap.org/**' >/dev/null 2>&1
# the style arrives but its tiles do not: the page must not report a working base map
basefail(){ # name  url pattern to refuse
  agent-browser network route "$2" --abort >/dev/null 2>&1
  agent-browser open "$BASE" >/dev/null 2>&1
  for i in {1..40}; do [ "$(ev 'window.__diag&&window.__diag.ready&&!!map.getLayer("water")&&window.__diag.base!=="loading"')" = "true" ] && break; agent-browser wait 300 >/dev/null 2>&1; done
  chk "$1" "[!!map.getLayer('water'),__diag.base,__diag.layers,__diag.findingLayers].join()" "true,failed,7,4"
  agent-browser network unroute "$2" >/dev/null 2>&1
}
basefail base_tile_list_fails '**/tiles.openfreemap.org/planet'
basefail base_tiles_fail '**/tiles.openfreemap.org/planet/**'
# a base map that never answers is worse than one that fails, because nothing reports an error
HUNG="${AGENT_BROWSER_SESSION:-default}-hung"
agent-browser --session "$HUNG" --init-script "${0:A:h}/base-never-arrives.js" open "$BASE" >/dev/null 2>&1
hung(){ agent-browser --session "$HUNG" eval "$1" 2>/dev/null | grep -vE '^$' | tail -1 | tr -d '"' | tr -d ' '; }
for i in {1..40}; do [ "$(hung 'window.__diag&&window.__diag.ready')" = "true" ] && break; agent-browser --session "$HUNG" wait 300 >/dev/null 2>&1; done
got=$(hung "[__diag.base,__diag.ready,__diag.layers,__diag.findingLayers,document.querySelectorAll('#rail .r-title')[0].innerText.length>9].join()")
if [ "$got" = "loading,true,7,4,true" ]; then pass=$((pass+1)); echo "PASS base_hung_keeps_data"
else fail=$((fail+1)); fails+=("base_hung_keeps_data (got '$got')"); echo "FAIL base_hung_keeps_data (got $got)"; fi
agent-browser --session "$HUNG" close >/dev/null 2>&1

echo "----------------------------------------"
echo "RESULT: $pass passed, $fail failed (of $((pass+fail)))"
if [ $fail -gt 0 ]; then printf '  - %s\n' "${fails[@]}"; exit 1; fi
