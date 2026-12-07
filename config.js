// Apne Supabase Project ki Details yahan daalein
const SUPABASE_URL = 'https://tzdovutetsztvsrjnebk.supabase.co';
const SUPABASE_ANON_KEY = 'sb_publishable_I7KxF_FW8DYpE3K8eb3HaA_50yFmHsG';
const DUMMY_DOMAIN = '@myschool.local';

const supabaseClient = window.supabase.createClient(SUPABASE_URL, SUPABASE_ANON_KEY);

// ID ko dummy email mein badalne ka function
function formatToEmail(customId) {
  return customId.trim().toLowerCase().replace(/\s+/g, '') + DUMMY_DOMAIN;
}

// Page Protection & Role Verification Function
async function verifyAccess(allowedRoles) {
  const { data: { session } } = await supabaseClient.auth.getSession();
  
  if (!session) {
    window.location.href = 'index.html';
    return null;
  }

  const { data: profile, error } = await supabaseClient
    .from('profiles')
    .select('*')
    .eq('id', session.user.id)
    .single();

  if (error || !profile || !allowedRoles.includes(profile.role)) {
    alert('Access Denied! Aapko is page ki anumati nahi hai.');
    window.location.href = 'index.html';
    return null;
  }

  return profile;
}

// Logout Function
async function logoutUser() {
  await supabaseClient.auth.signOut();
  window.location.href = 'index.html';
}
