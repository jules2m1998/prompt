// État lexical éphémère par document. Aucun historique de transcription dans le moteur.
function newThread(){
 return {topic:null,previous:null,until:0,remaining:0}
}
function nextTurn(index,state,text,{origin='remote',stable=true,now=Date.now()}={}){
 const before=state.topic
 const expired=before!==null&&(now>=state.until||state.remaining<=0||!index[before])
 const live=expired?newThread():state
 const active=live.topic
 const prior=active===null?null:index[active].entry
 function decision(label,why,id=-1,next=live,excerpt=''){
  return {label,why,id,next,before,excerpt}
 }
 const line=text.trim(),q=plainQuestion(line)
 if(!stable||!q||origin!=='remote'){
  return {...decision(!stable?'En cours':'Écoute',!stable?'La formulation peut encore changer.':'Seul l’interlocuteur peut déclencher une suggestion.'),ignore:true}
 }
 const change=/\b(?:autre (?:sujet|question|chose)|changeons de sujet|passons (?:maintenant )?a|parlons maintenant|pour changer de sujet|laissons de cote)\b/.test(q)
 const back=/\b(?:revenons|retournons|pour revenir|tout a l heure|sujet precedent|sujet d avant)\b/.test(q)
 const request=/[?？]/.test(line)||/^(?:et )?(?:comment|pourquoi|qui|quand|combien|qu |quel|decrivez|expliquez|dites|presentez|parle|raconte|donnez|pourriez|peux|pouvez|avez vous|etes vous|j aimerais|je voudrais|est ce|concretement)/.test(q)
 if(!request&&!change&&!back)return {...decision('Remarque','Aucune demande détectée. Le sujet reste inchangé.'),ignore:true}
 const standalone=searchNotes(index,line+(request&&/[?？]/.test(line)?'':' ?'))
 const facts=signals(q).concepts
 const missing=facts.some(tag=>['Résultat','Rémunération','Budget'].includes(tag))
 const teamReaction=/\b(equipe|collegues|ils|elles|collaborateurs|developpeurs)\b/.test(q)&&/\b(reagi\w*|reaction\w*|pense\w*|accepte\w*)\b/.test(q)
 const implicit=/\b(ca|cela|ce choix|cette decision|ce moment|cette situation|la dessus|ensuite|concretement|a ce propos|ce point|ce sujet)\b/.test(q)||/^et (pourquoi|comment|quand|qui|combien|apres|alors)$/.test(q)
 const action=/^(?:et )?(?:concretement|ensuite|qu avez vous fait|vous avez fait quoi|comment avez vous procede|quelle (?:a ete votre )?solution|qu est ce que vous avez fait|comment avez vous reagi|comment avez vous fait)(?: (?:concretement|ensuite|a ca|alors|qu avez vous fait|vous avez fait quoi|a cela|qu est ce que vous avez fait|comment avez vous fait))*$/.test(q)
 const countDevelopers=/^(?:et )?(?:avec )?combien de developpeurs(?: dans (?:l|votre) equipe)?$/.test(q)
 const known=standalone.id
 const decrement={...live,remaining:Math.max(0,live.remaining-1)}
 const fresh=id=>({topic:id,previous:active!==id?active:live.previous,until:now+90000,remaining:3})
 if(standalone.reason.startsWith('Plusieurs'))return decision('Ambiguïté','Deux sujets se concurrencent. Il faut un indice supplémentaire.',-1,newThread())
 if(teamReaction&&!standalone.ranked[0]?.exact){
  return decision(prior&&!change?'Relance sans réponse':'Information absente',prior&&!change?'La réaction demandée concerne l’équipe. Le passage actif ne suffit pas à établir ce qu’elle a pensé.':'La réaction de l’équipe n’est pas établie.',-1,change?newThread():decrement)
 }
 if(missing&&known<0){
  const unrelated=facts.includes('Rémunération')||facts.includes('Budget')||change
  return decision(unrelated?'Nouveau sujet sans réponse':'Information absente',standalone.reason,-1,unrelated?newThread():decrement)
 }
 if(change&&known<0)return decision('Rupture explicite','Le changement annoncé ferme le sujet précédent. Aucune note ne répond à la suite.',-1,newThread())
 if(back&&known<0&&/\b(sujet precedent|sujet d avant)\b/.test(q)&&live.previous!==null){
  if(/^(?:revenons|retournons) au sujet (?:precedent|d avant)$/.test(q)){
   return decision('Retour','La demande vise explicitement le sujet précédent.',live.previous,fresh(live.previous))
  }
 }
 if(!countDevelopers&&known>=0&&(!action||change||back||standalone.ranked[0].exact)){
  const candidate=index[known].entry
  const same=known===active
  const label=same?'Même sujet':back?'Retour explicite':active===null?'Sujet identifié':'Changement de sujet'
  const clues=standalone.ranked[0].tags.join(', ')||'termes communs'
  return decision(label,(change?'Transition explicite. ':'')+'La question seule désigne « '+candidate.name+' » ('+clues+').',known,fresh(known))
 }
 if(expired)return decision('Contexte expiré','Le sujet précédent est trop ancien pour interpréter cette relance.',-1,newThread())
 if(!prior)return decision('Contexte insuffisant','Aucun sujet actif ne permet de préciser la demande.',-1,newThread())
 const statements=prior.body.split(/(?<=[.!?])\s+|\n+/)
 if(countDevelopers){
  const evidence=statements.find(s=>/\b(?:equipe de|avec) (?:\d+|deux|trois|quatre|cinq|six|sept|huit|neuf|dix) developpeurs\b/.test(plainQuestion(s)))
  return evidence?decision('Relance','Le passage actif précise le nombre de développeurs.',active,decrement,evidence)
   :decision('Relance sans réponse','Ce passage ne précise pas le nombre de développeurs.',-1,decrement)
 }
 if(action){
  const evidence=statements.find(s=>/^(?:j ai|nous avons|on a|je me suis|nous sommes) (?:propose|commence|decide|mis|fait|organise|cree|lance|choisi|observe|modifie|livre|concu|remplace|prepare|priorise)\b/.test(plainQuestion(s)))
  if(evidence)return decision('Relance','La demande porte sur une action. « '+prior.name+' » contient une action précise, sans autre sujet annoncé.',active,decrement,evidence)
  return decision('Relance sans réponse','Le sujet est connu, mais aucune action précise n’a été repérée dans ce passage.',-1,decrement)
 }
 if(implicit||/^pourquoi$/.test(q))return decision('Relance incertaine','La référence est trop vague pour sélectionner une réponse.',-1,decrement)
 return decision('Sujet non reconnu','La question ne correspond pas assez aux notes. Le sujet précédent est écarté.',-1,newThread())
}
let liveThread=newThread()
