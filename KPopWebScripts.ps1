@"
<script>
const API_BASE = 'http://localhost:52199';
const emojiMap = {
Happy:['😄','😃','😀','😊','🥰','😺'],
Hungry:['🍎','🍔','🍕','🥪','🌮','🍜','🥐'],
Sleepy:['😴','😪','💤','🌙','🛌'],
Grumpy:['😠','😤','⚠️','🔥','💢'],
Panicked:['😱','🚨','💥','⚡','🆘'],
Playful:['🛹','🎾','⚽','🚗','🎮','🎨','🎪'],
Excited:['🎉','🎊','🥳','🎈','✨','⭐'],
Loving:['❤️','💕','💖','💝','💗','🥰'],
Curious:['🤔','🧐','🔍','❓','💡'],
Zen:['🧘','☮️','🕉️','🌸','🍃'],
Party:['🎉','🎊','🥳','🍾','🎵','💃','🕺'],
Caffeinated:['☕','☕','☕','⚡','🔋','💪']
};

function getRandomEmoji(mood){
  const emojis = emojiMap[mood]||['😊'];
  return emojis[Math.floor(Math.random()*emojis.length)];
}

function performAction(mousse,action){
  fetch(`${API_BASE}/tmousse/action?id=${mousse}&action=${action}`)
  .then(r=>r.json()).then(res=>updateDashboard(res)).catch(e=>console.warn(e));
}

function fetchStats(){
  fetch(`${API_BASE}/tmousse/stats`)
  .then(r=>r.json())
  .then(data=>updateDashboard(data))
  .catch(e=>console.warn(e));
}

function updateDashboard(data){
  if(!data) return;
  ['M1','M2'].forEach(m=>{
    const mLower = m.toLowerCase();
    if(data[m]){
      const mousse = data[m];
      document.getElementById('emoji-'+mLower).textContent = getRandomEmoji(mousse.Mood);
      document.getElementById('personality-'+mLower).textContent = mousse.Personality||'';
      ['energy','hunger','happiness'].forEach(stat=>{
        const val = mousse[stat.charAt(0).toUpperCase()+stat.slice(1)];
        document.getElementById(stat+'-'+mLower).style.width = val+'%';
        document.getElementById(stat+'-'+mLower).textContent = val+'%';
        document.getElementById(stat+'-'+mLower+'-value').textContent = val+'%';
      });
      document.getElementById('activities-'+mLower).textContent = mousse.ActivityCount;
      document.getElementById('feeds-'+mLower).textContent = mousse.FeedCount;
      document.getElementById('coffees-'+mLower).textContent = mousse.CoffeeCount;
      document.getElementById('naps-'+mLower).textContent = mousse.NapCount;
      document.getElementById('last-msg-'+mLower).textContent = mousse.LastMessage;
    }
  });
  if(data.Relationship!==undefined){
    const val = data.Relationship;
    document.getElementById('relationship').style.width = val+'%';
    document.getElementById('relationship').textContent = val+'%';
    document.getElementById('relationship-value').textContent = val+'%';
  }
  document.getElementById('total-interactions').textContent = data.TotalInteractions||0;
  document.getElementById('consecutive-days').textContent = data.ConsecutiveDays||0;
  document.getElementById('last-update').textContent = new Date().toLocaleTimeString();
}

fetchStats();
setInterval(fetchStats,2000);

// Theme detection
const darkMode = window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches;
if(darkMode) document.body.style.background = 'linear-gradient(135deg,#2c3e50,#34495e)';
</script>
"@
