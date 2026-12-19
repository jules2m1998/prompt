const profile='M0 0C240 15 370 133 418 310C439 387 570 434 570 479C570 518 482 518 526 570Q567 618 484 632Q468 637 510 646Q554 655 522 692C498 719 539 749 526 799C503 878 337 803 278 848Q247 874 229 1024H0Z'
function dot(x,y,r){return 'M'+(x+r)+' '+y+'a'+r+' '+r+' 0 1 1 '+(-r*2)+' 0a'+r+' '+r+' 0 1 1 '+(r*2)+' 0Z'}
function study(id,slug,idea,note,base,...parts){
 return {id,slug,idea,note,bg:[base,base],parts}
}
const concepts=[
study('D1','virgule','Le mot en suspens','Une virgule remplace le point du premier dessin. Elle donne au visage une pause, comme une respiration entre deux phrases.','#ff5032',
 ['profil','#ffefd5',profile],
 ['virgule','#511733','M664 541C664 431 849 422 849 555C849 649 795 746 674 770Q754 699 755 636C699 641 664 601 664 541Z']),
study('D2','duo','Deux voix','Deux profils regardent dans la même direction. La voix qui accompagne reste légèrement en retrait.','#371641',
 ['voix','#fe4f65','M0 0H185C356 25 537 185 558 308C573 390 718 465 718 501C718 536 642 543 681 582Q720 621 633 640Q702 650 685 679C646 745 708 756 682 822C658 884 526 808 450 859Q415 886 400 1024H0Z'],
 ['profil','#ffe3b8',profile],['mot','#ffe1a3',dot(843,638,60)]),
study('D3','phrase','La voix prend forme','Le mot devient un trait de lumière qui remonte vers la caméra. C’est le croisement entre le visage et le ruban.','#102852',
 ['profil','#76bdff',profile],
 ['souffle','#76ffe1','M600 638C810 567 729 315 1024 304V505C817 479 877 711 600 638Z'],
 ['eclat','#ecfffb','M600 638C806 626 806 388 1024 402V504C816 474 874 708 600 638Z']),
study('E1','courant','Le courant','Une courbe ample, un pli et beaucoup d’air. Le mouvement de la voix reste le signe principal.','#004846',
 ['dessous','#16bc99','M0 401C267 351 415 744 696 562C416 957 220 552 0 660Z'],
 ['ruban','#75fcd5','M168 652C524 886 485 170 1024 256V513C670 382 645 1030 168 652Z'],
 ['pli','#c1ffdc','M168 652C539 890 532 131 1024 256V340C558 228 567 927 168 652Z']),
study('E2','initiale','Le P en ruban','Le ruban se replie pour dessiner le P de Prompt. La boucle doit rester ouverte, même à 32 pixels.','#083d47',
 ['retour','#18c6ad','M254 358C275 182 388 126 546 126C750 126 867 219 867 386C867 569 712 676 506 676H387L432 495H536C628 495 686 458 686 385C686 318 634 289 551 289C421 289 356 309 254 358Z'],
 ['boucle','#6cffe1','M253 364C280 170 398 126 546 126C737 126 867 210 867 386C867 440 854 484 825 528C859 339 712 288 549 290C444 292 431 396 416 483L399 514L187 712Z'],
 ['trait','#d4ffda','M166 888L253 364Q285 132 543 126C404 170 445 389 414 525L367 785Q351 886 247 888Z']),
study('E3','impulsion','Le point de lecture','Une perle indique la position dans la phrase. Deux courbes se croisent comme les voix de l’entretien.','#31216e',
 ['contrechant','#9e7df9','M0 265C418 224 438 896 1024 524V770C459 969 245 409 0 487Z'],
 ['ruban','#65cbff','M0 665C439 719 531 224 1024 207V445C634 402 399 940 0 808Z'],
 ['curseur','#fff5be',dot(568,483,106)]),
study('F1','solo','Sous les projecteurs','Le point et sa silhouette donnent une échelle humaine au faisceau. La personne qui parle occupe le centre.','#181729',
 ['lumiere','#ff9d42','M351 220H673L1064 1024H-40Z'],
 ['centre','#ffe09d','M416 220H608L817 1024H207Z'],
 ['scene','#241b31','M0 873Q512 676 1024 873V1024H0Z'],
 ['personne','#271a30',dot(512,550,74)+'M391 799L399 727Q404 650 512 650Q620 650 625 727L633 799Z'],
 ['source','#fff0c2','M321 157H703a40 40 0 1 1 0 80H321a40 40 0 1 1 0-80Z']),
study('F2','rideau','En coulisses','Le rideau s’écarte devant une scène éclairée. Une lecture plus théâtrale, sans visage ni lettre.','#ffbb69',
 ['lueur','#fff1b4','M455 0H569L810 1024H214Z'],
 ['gauche','#a30e46','M0 0H467Q462 516 172 716Q256 803 278 1024H0Z'],
 ['droite','#a30e46','M1024 0H557Q562 516 852 716Q768 803 746 1024H1024Z'],
 ['velours','#ed4258','M0 0H320Q308 545 0 710ZM1024 0H704Q716 545 1024 710Z']),
study('F3','papier','La feuille de lumière','Une feuille se déroule depuis l’encoche. La courbe de la page reprend le mouvement du fil.','#191825',
 ['revers','#ef6e39','M118 751Q311 661 512 740T890 715L824 871Q731 946 475 864T118 900Z'],
 ['feuille','#ffbc55','M267 224H757L894 713C623 973 333 551 118 900Z'],
 ['pli','#ffe9a0','M268 240H754L855 567C583 795 352 483 151 766Z'],
 ['encoche','#2c1c34','M241 152H783a55 55 0 1 1 0 110H241a55 55 0 1 1 0-110Z'],
 ['bord','#fff6ce','M287 226H737a22 22 0 1 1 0 44H287a22 22 0 1 1 0-44Z'])
]
if(typeof module!=='undefined')module.exports=concepts
