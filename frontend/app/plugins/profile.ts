export default defineNuxtPlugin(async()=>{const {user,loadProfile}=useBuhos();if(user.value){try{await loadProfile()}catch(e){console.error(e)}}})
