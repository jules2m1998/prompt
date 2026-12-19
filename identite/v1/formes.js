// Explorations vectorielles. Les effets de la visionneuse restent indépendants des SVG.
const concepts=[
 {id:'A',slug:'guillemets',title:'Les guillemets',idea:'La parole écrite',style:'Graphique',name:'Réplique',note:'Le signe se lit vite en petit. Peut aussi évoquer un recueil de citations.',bg:['#284cff','#1010bb'],parts:[
 ['guillemet-gauche','#d3eeff','M157 768Q140 322 516 206Q368 344 346 485H459L421 768Z'],
 ['guillemet-droit','#ffffff','M537 768Q520 322 896 206Q748 344 726 485H839L801 768Z']]},
 {id:'B',slug:'signet',title:'Le signet',idea:'Retrouver le bon passage',style:'Éditorial',name:'Prompt',note:'La découpe se reconnaît en miniature. L’univers du livre prend le dessus sur la voix.',bg:['#fff8eb','#eddcc5'],parts:[
 ['verso','#941423','M337 0H738V911L538 746L337 911Z'],
 ['ruban','#ed241c','M293 0H703V880L498 716L293 880Z'],
 ['pli','#ff7857','M550 0H703V166Q689 58 550 0Z']]},
 {id:'C',slug:'regard',title:'Le regard',idea:'Garder le contact visuel',style:'Optique',name:'Vis-à-vis',note:'Le lien avec la caméra est immédiat. Un œil peut donner une impression de surveillance.',bg:['#182245','#06091a'],parts:[
 ['arc-inferieur','#58e3ff','M105 535Q511 820 919 535Q526 1080 105 535Z'],
 ['arc-superieur','#577aff','M82 501Q492 -93 942 501Q518 199 82 501Z'],
 ['centre','#f6fcff','M617 512A105 105 0 1 1 407 512A105 105 0 1 1 617 512Z']]},
 {id:'D',slug:'souffle',title:'Le mot soufflé',idea:'Un mot au bon moment',style:'Affiche',name:'Coulisse',note:'Un visage et un mot suffisent pour suggérer une présence discrète. Le point peut être lu comme une bulle.',bg:['#ff694b','#d82621'],parts:[
 ['profil','#fff1dd','M0 0C260 36 366 144 440 330C463 389 580 424 596 474C610 520 512 518 564 574Q599 616 529 642Q507 651 551 659Q591 671 563 704C537 730 572 764 561 804C539 872 402 810 330 842Q295 860 264 1024H0Z'],
 ['mot','#ffcf31','M818 632A68 68 0 1 1 682 632A68 68 0 1 1 818 632Z']]},
 {id:'E',slug:'fil',title:'Le fil',idea:'Suivre la voix',style:'Organique',name:'Fil de voix',note:'Le croisement garde du mouvement en monochrome. Il faut tester si la forme évoque assez la parole.',bg:['#00665c','#002b2c'],parts:[
 ['retour','#09a490','M0 501C286 436 371 883 665 437C759 288 905 261 1024 315V535C798 351 706 628 577 751Q359 939 0 709Z'],
 ['depart','#6dddb6','M0 501C221 467 307 668 530 600C418 795 256 814 0 709Z'],
 ['elan','#c2ffe1','M214 766C564 800 404 245 838 234Q941 228 1024 279V506C694 299 544 817 214 766Z']]},
 {id:'F',slug:'scene',title:'La scène',idea:'La lumière sous l’encoche',style:'Scénique',name:'Coulisse',note:'Le faisceau rappelle la scène et le bord supérieur de l’écran. Il peut aussi faire penser à une lampe.',bg:['#29252d','#090910'],parts:[
 ['faisceau','#b97423','M325 295H699L925 827Q512 973 99 827Z'],
 ['coeur','#ffbd4c','M372 295H652L781 683Q512 772 243 683Z'],
 ['rampe','#fff2a6','M274 228H750A40 40 0 0 1 750 308H274A40 40 0 0 1 274 228Z']]}
]
if(typeof module!=='undefined')module.exports=concepts
