/**
 * Demo data for FindMyStay (for illustration / demos only).
 *
 *   node scripts/seed-demo.js                       add demo data (safe to re-run, never duplicates)
 *   node scripts/seed-demo.js --for you@gmail.com   ...and also add chats, saved homes and notifications to YOUR account
 *   node scripts/seed-demo.js --clear               remove ALL demo data again (add --for to clean that account too)
 *
 * Everything it creates has an id starting with "demo", so your real data is never touched.
 * Demo accounts log in with  demo.<name>@findmystay.demo  /  Demo@12345   (e.g. demo.priya@findmystay.demo)
 */
const fs = require('node:fs');
const path = require('node:path');
const { db, auth, FV, Timestamp } = require('../src/firebase');
const { uploadImage } = require('../src/cloudinary');
const { ensureChat, createMessage, makeChatId } = require('../src/chat-service');

const args = process.argv.slice(2);
const CLEAR = args.includes('--clear');
const FOR_EMAIL = args.includes('--for') ? args[args.indexOf('--for') + 1] : null;
const PASSWORD = 'Demo@12345';
const T = (d) => Timestamp.fromDate(d);
const ago = (days) => new Date(Date.now() - days * 86400000);
const inDays = (days, hour = 17) => { const d = new Date(Date.now() + days * 86400000); d.setHours(hour, 0, 0, 0); return d; };

// ------------------------------------------------------------------ data
const LOC = { // [lat, lng] of real localities
  'Mukherjee Nagar': [28.7087, 77.2102], 'Laxmi Nagar': [28.6304, 77.2773], 'Sector 62, Noida': [28.627, 77.3649],
  'Knowledge Park, Greater Noida': [28.4744, 77.504], 'Sector 29, Gurgaon': [28.4595, 77.0266], 'Saket': [28.5245, 77.2066],
  'Andheri West': [19.1364, 72.8296], 'Powai': [19.1176, 72.906], 'Koramangala': [12.9352, 77.6245], 'HSR Layout': [12.9116, 77.6389],
  'Indiranagar': [12.9784, 77.6408], 'Kothrud': [18.5074, 73.8077], 'Hinjewadi': [18.5912, 73.7389], 'Gachibowli': [17.4401, 78.3489],
  'Madhapur': [17.4483, 78.3915], 'Kondapur': [17.4617, 78.3643], 'Salt Lake': [22.5867, 88.417], 'Malviya Nagar': [26.8546, 75.8186],
};
const AM = { W: 'WiFi', A: 'AC', M: 'Meals', L: 'Laundry', P: 'Parking', B: 'Power Backup' };

const USERS = [
  // uid, name, role, age, occupation, city, area, budget min, max, move-in, interests, looking for flatmate, face (index into face photos, null = initials)
  ['demoPriya', 'Priya Sharma', 'professional', 26, 'Software Engineer', 'Delhi NCR', 'Noida Sector 62', 10000, 16000, 'Next month', ['Fitness', 'Music', 'Travel'], true, 0],
  ['demoArjun', 'Arjun Mehta', 'professional', 24, 'Data Analyst', 'Delhi NCR', 'Gurgaon', 12000, 18000, 'Immediately', ['Gaming', 'Tech', 'Movies'], true, 1],
  ['demoRiya', 'Riya Verma', 'student', 21, 'B.Com student', 'Delhi NCR', 'Mukherjee Nagar', 6000, 10000, 'July', ['Reading', 'Art', 'Cooking'], true, 2],
  ['demoKabir', 'Kabir Singh', 'student', 23, 'MBA student', 'Bengaluru', 'Koramangala', 9000, 14000, 'Next month', ['Sports', 'Music', 'Travel'], true, null],
  ['demoNisha', 'Nisha Patel', 'professional', 27, 'UX Designer', 'Bengaluru', 'HSR Layout', 14000, 20000, 'Immediately', ['Art', 'Cooking', 'Movies'], true, null],
  ['demoRahul', 'Rahul Deshmukh', 'professional', 25, 'Mechanical Engineer', 'Pune', 'Hinjewadi', 8000, 13000, 'Next month', ['Fitness', 'Gaming'], true, null],
  ['demoAnanya', 'Ananya Iyer', 'student', 22, 'Design student', 'Mumbai', 'Powai', 12000, 18000, 'August', ['Art', 'Music', 'Reading'], true, null],
  ['demoVikram', 'Vikram Reddy', 'professional', 29, 'Product Manager', 'Hyderabad', 'Gachibowli', 15000, 22000, 'Immediately', ['Tech', 'Travel', 'Sports'], true, null],
  ['demoSunita', 'Sunita Agarwal', 'professional', 45, 'Property owner', 'Delhi NCR', '', 0, 0, '', [], false, null],
  ['demoManoj', 'Manoj Kumar', 'professional', 50, 'Property owner', 'Mumbai', '', 0, 0, '', [], false, null],
];
const U = Object.fromEntries(USERS.map((u) => [u[0], u]));

// id, type, city, locality, title, rent, gender, furnishing, amenity codes, [single,double,triple] sharing rents, owner (null = FindMyStay managed), verified, active, description
const LISTINGS = [
  ['demoPg01', 'PG', 'Delhi NCR', 'Mukherjee Nagar', 'Green Nest PG', 9000, 'Boys', 'Furnished', 'WAML', [12000, 9000, 7000], null, true, true, 'Clean, well-maintained PG a short walk from Mukherjee Nagar coaching hubs. Homely food, daily housekeeping and 24x7 water.'],
  ['demoPg02', 'PG', 'Delhi NCR', 'Laxmi Nagar', 'Sunrise Girls PG', 8500, 'Girls', 'Furnished', 'WML', [11000, 8500, 6500], null, true, true, 'Safe PG for girls with CCTV, biometric entry and a warden on site. Metro station 5 minutes away.'],
  ['demoPg03', 'PG', 'Delhi NCR', 'Sector 62, Noida', 'Urban Stay PG', 11000, 'Any', 'Furnished', 'WAMB', [14000, 11000, 8500], null, true, true, 'Modern PG close to Sector 62 IT offices. High-speed WiFi, power backup and a common lounge.'],
  ['demoPg04', 'PG', 'Delhi NCR', 'Knowledge Park, Greater Noida', 'CampusNest PG', 7500, 'Boys', 'Semi', 'WML', [9500, 7500, 6000], null, true, true, 'Budget PG for college students near Knowledge Park with study tables and unlimited meals.'],
  ['demoPg05', 'PG', 'Bengaluru', 'Koramangala', 'Koramangala Comfort PG', 13500, 'Any', 'Furnished', 'WAMLB', [17000, 13500, 10000], null, true, true, 'Premium co-living PG in the heart of Koramangala, walking distance to cafes and startups.'],
  ['demoPg06', 'PG', 'Bengaluru', 'HSR Layout', 'HSR Heights PG', 12000, 'Girls', 'Furnished', 'WAML', [15000, 12000, 9000], null, true, true, 'Women-only PG in HSR Layout with home-style meals, laundry and a rooftop sit-out.'],
  ['demoPg07', 'PG', 'Pune', 'Hinjewadi', 'Hinjewadi Tech PG', 9500, 'Boys', 'Furnished', 'WAMB', [12000, 9500, 7500], null, true, true, 'PG for IT professionals, 10 minutes from Hinjewadi Phase 1 with shuttle access.'],
  ['demoPg08', 'PG', 'Hyderabad', 'Gachibowli', 'Gachibowli Grand PG', 10500, 'Any', 'Furnished', 'WAMLB', [13500, 10500, 8000], null, true, true, 'Spacious rooms, gym access and a food court menu in the heart of the financial district.'],
  ['demoHostel01', 'Hostel', 'Delhi NCR', 'Mukherjee Nagar', 'Scholars Hostel', 6000, 'Boys', 'Furnished', 'WML', [8000, 6000, 4500], null, true, true, 'Quiet hostel built for UPSC and competitive-exam aspirants, with 24-hour study hall.'],
  ['demoHostel02', 'Hostel', 'Mumbai', 'Andheri West', "Pearl Women's Hostel", 11000, 'Girls', 'Furnished', 'WAML', [14000, 11000, 8500], null, true, true, 'Secure hostel for women near Andheri station, with meals and laundry included.'],
  ['demoHostel03', 'Hostel', 'Pune', 'Kothrud', 'Metro Hostel', 6500, 'Any', 'Furnished', 'WML', [8500, 6500, 5000], null, true, true, 'Student-friendly hostel close to Kothrud colleges and the metro.'],
  ['demoHostel04', 'Hostel', 'Hyderabad', 'Madhapur', 'Techie Hostel', 8000, 'Boys', 'Furnished', 'WAMB', [10500, 8000, 6000], null, true, true, 'Hostel for working men in Madhapur with WiFi, power backup and a TV lounge.'],
  ['demoHostel05', 'Hostel', 'Kolkata', 'Salt Lake', 'Lakeview Hostel', 5500, 'Any', 'Semi', 'WM', [7500, 5500, 4000], null, true, true, 'Affordable hostel near Salt Lake Sector V with Bengali home-cooked meals.'],
  ['demoHostel06', 'Hostel', 'Jaipur', 'Malviya Nagar', 'Pink City Hostel', 5000, 'Girls', 'Furnished', 'WL', [7000, 5000, 3800], null, true, true, "Girls' hostel in Malviya Nagar with a warden, CCTV and a mess."],
  ['demoFlat01', 'Flat', 'Delhi NCR', 'Sector 62, Noida', '2BHK Flat near Metro', 24000, 'Any', 'Semi', 'WPB', null, 'demoSunita', true, true, 'Bright 2BHK on the 4th floor, 5 minutes from Sector 62 metro. Lift, covered parking and 24x7 security.'],
  ['demoFlat02', 'Flat', 'Delhi NCR', 'Saket', '1BHK Studio Flat', 18000, 'Any', 'Furnished', 'WAP', null, 'demoSunita', false, true, 'Fully furnished studio in Saket, ideal for a single professional or a couple. Close to Select Citywalk.'],
  ['demoFlat03', 'Flat', 'Delhi NCR', 'Sector 29, Gurgaon', '3BHK Family Flat', 38000, 'Any', 'Semi', 'APB', null, 'demoSunita', true, true, 'Spacious 3BHK in a gated society with a clubhouse, park and two parking slots.'],
  ['demoFlat04', 'Flat', 'Mumbai', 'Powai', '2BHK Flat with Lake View', 42000, 'Any', 'Furnished', 'WAPB', null, 'demoManoj', true, true, 'Furnished 2BHK facing Powai lake, near IIT Bombay and Hiranandani. Society gym and pool.'],
  ['demoFlat05', 'Flat', 'Bengaluru', 'Koramangala', '1BHK Flat in Koramangala', 28000, 'Any', 'Furnished', 'WAP', null, 'demoNisha', false, true, 'Compact furnished 1BHK on a quiet street, 10 minutes from Forum Mall.'],
  ['demoFlat06', 'Flat', 'Pune', 'Kothrud', '2BHK Flat in Kothrud', 26000, 'Any', 'Semi', 'WP', null, 'demoManoj', false, false, 'Well-ventilated 2BHK in a peaceful Kothrud lane. (Hidden from the app: used to demo the Show/Hide switch.)'],
  ['demoRoom01', 'Room', 'Delhi NCR', 'Sector 62, Noida', 'Furnished Room in Shared Flat', 9000, 'Any', 'Furnished', 'WA', null, 'demoPriya', true, true, 'Private furnished room in a 3BHK shared with two friendly professionals. Bills split equally.'],
  ['demoRoom02', 'Room', 'Bengaluru', 'Indiranagar', 'Single Room with Attached Bath', 14000, 'Any', 'Furnished', 'WAL', null, 'demoNisha', false, true, 'Airy single room with attached bathroom in a 2BHK on 100 Feet Road.'],
  ['demoRoom03', 'Room', 'Pune', 'Hinjewadi', 'Room near Hinjewadi Phase 1', 8000, 'Boys', 'Semi', 'WP', null, 'demoRahul', false, true, 'Room in a 2BHK, 10-minute bike ride to Phase 1. Looking for a clean, easygoing flatmate.'],
  ['demoRoom04', 'Room', 'Hyderabad', 'Kondapur', 'Room in 3BHK, Kondapur', 11000, 'Any', 'Furnished', 'WAL', null, 'demoVikram', false, true, 'Furnished room in a 3BHK with balcony, close to Botanical Garden.'],
];

const REVIEWS = { // listing id -> [reviewer uid, stars, text, days ago]
  demoPg01: [['demoRiya', 5, 'Food is genuinely good and the owner is very responsive. Felt safe throughout.', 14], ['demoArjun', 4, 'Rooms are clean, WiFi sometimes slows down in the evening.', 30]],
  demoPg02: [['demoRiya', 5, 'Warden is strict about safety but very caring. Great for first-time girls.', 9]],
  demoPg03: [['demoArjun', 4, 'Great location for Noida offices. Food is average but everything else is solid.', 20], ['demoPriya', 5, 'Loved the lounge and the power backup. Worth the price.', 41]],
  demoPg05: [['demoKabir', 5, 'Best PG I have stayed in. Walkable to everything in Koramangala.', 6], ['demoNisha', 4, 'Pricey but premium. Housekeeping is excellent.', 18]],
  demoPg07: [['demoRahul', 4, 'Shuttle service to Hinjewadi saves a lot of time.', 12]],
  demoHostel01: [['demoRiya', 4, 'Silent study hall is a huge plus during exam season.', 25]],
  demoHostel02: [['demoAnanya', 5, 'Very safe, close to the station and the food is great.', 8]],
  demoFlat01: [['demoArjun', 5, 'Sunita aunty is a wonderful landlord. Flat matches the photos.', 33], ['demoRiya', 4, 'Good flat and the society is peaceful.', 50]],
  demoFlat04: [['demoAnanya', 5, 'The lake view in the evening is unbeatable.', 16]],
  demoRoom01: [['demoArjun', 4, 'Friendly flatmates and a tidy flat.', 22]],
};

const POSTS = [
  // id, owner, kind, title, description, city, locality, rent, gender, occupation, move-in days, room photo seed, self photo (face idx)
  ['demoPost01', 'demoPriya', 'have_room', 'Spacious room in Sector 62, Noida', 'I have a furnished room in a 3BHK near the metro. Looking for a clean, respectful flatmate (working professional). Rent includes WiFi; electricity is split.', 'Delhi NCR', 'Sector 62, Noida', 9000, 'Female', 'Professional', 12, 0, 0],
  ['demoPost02', 'demoArjun', 'need_room', 'Working professional looking for a room in Gurgaon', 'Data analyst, non-smoker, early sleeper. Looking for a room or a flatmate near Cyber City. Can move in immediately.', 'Delhi NCR', 'Gurgaon', 15000, 'Any', 'Professional', 3, 0, 1],
  ['demoPost03', 'demoRiya', 'need_room', 'Student seeking girls-only room near DU', 'B.Com final-year student looking for a shared room close to North Campus. Quiet, studious and tidy.', 'Delhi NCR', 'Mukherjee Nagar', 7000, 'Female', 'Student', 20, 0, 2],
  ['demoPost04', 'demoKabir', 'have_room', 'Roommate wanted in Koramangala 5th Block', 'Second bedroom available in a 2BHK. Walking distance to Sony Signal. Prefer a student or young professional.', 'Bengaluru', 'Koramangala', 12000, 'Any', 'Any', 10, 1, 1],
  ['demoPost05', 'demoNisha', 'have_room', 'Room in HSR Layout for a woman', 'Sunny room with attached bath in a 3BHK with two other women. Pet-friendly, vegetarian kitchen.', 'Bengaluru', 'HSR Layout', 14000, 'Female', 'Professional', 15, 2, 2],
  ['demoPost06', 'demoRahul', 'need_room', 'Looking for a flatmate near Hinjewadi', 'I work night shifts so I need a quiet place. Happy to share a 2BHK and split expenses.', 'Pune', 'Hinjewadi', 9000, 'Male', 'Professional', 7, 1, 0],
  ['demoPost07', 'demoAnanya', 'need_room', 'Design student looking for a room in Powai', 'Starting my masters in August. Looking for a girls-only shared flat near IIT Bombay.', 'Mumbai', 'Powai', 15000, 'Female', 'Student', 35, 0, 2],
  ['demoPost08', 'demoVikram', 'have_room', 'Room available in Kondapur 3BHK', 'Furnished room with balcony. Society has a gym and pool. Looking for a tidy, friendly flatmate.', 'Hyderabad', 'Kondapur', 11000, 'Any', 'Professional', 14, 3, 1],
];

const ENQUIRIES = [ // id, user, listing, phone, message, status, days ago
  ['demoEnq01', 'demoRiya', 'demoPg02', '9999900003', 'Hi, is a single-sharing bed available from July? Do you provide food on Sundays?', 'new', 1],
  ['demoEnq02', 'demoKabir', 'demoPg05', '9999900004', 'Looking for a double-sharing room from next month. Can I visit this weekend?', 'contacted', 3],
  ['demoEnq03', 'demoRahul', 'demoHostel03', '9999900006', 'What are the mess timings and is there a security deposit?', 'closed', 9],
  ['demoEnq04', 'demoArjun', 'demoPg03', '9999900002', 'Please share availability and photos of the AC rooms.', 'new', 0],
  ['demoEnq05', 'demoAnanya', 'demoHostel02', '9999900007', 'Do you allow guests on weekends?', 'contacted', 2],
];

const VISITS = [ // id, seeker, listing, days from now, hour, status, [chat lines: [from-uid or 'seeker'/'owner', text]]
  ['demoVisit01', 'demoArjun', 'demoFlat01', 2, 17, 'pending', [['seeker', 'Hi! Is the 2BHK still available? I would like to see it this week.'], ['owner', 'Yes, it is. Tomorrow evening works for me too.']]],
  ['demoVisit02', 'demoKabir', 'demoFlat05', 3, 11, 'confirmed', [['seeker', 'Hello, I am interested in the Koramangala 1BHK.'], ['owner', 'Great! Confirmed for 11 AM. I will share the exact location.']]],
  ['demoVisit03', 'demoAnanya', 'demoFlat04', 5, 15, 'declined', [['seeker', 'Hi, can I visit on Friday afternoon?'], ['owner', 'Sorry, the flat is booked for that day. Please check next week.']]],
  ['demoVisit04', 'demoRiya', 'demoRoom01', 1, 18, 'confirmed', [['seeker', 'Hi Priya, I saw your room listing. Is it open to students?'], ['owner', 'Yes, absolutely! See you tomorrow at 6.']]],
];

// ------------------------------------------------------------------ helpers
/** True unless this conversation already has messages – keeps re-runs from duplicating chats. */
async function chatIsNew(a, b, propertyId) {
  const snap = await db.collection('chats').doc(makeChatId(a, b, propertyId)).get();
  return !(snap.exists && snap.get('lastMessage'));
}
const jitter = (i, axis) => (((i * (axis ? 37 : 53)) % 100) - 50) / 10000; // ~±500 m so pins do not overlap
const tr = (url, t) => (url.includes('/upload/') ? url.replace('/upload/', `/upload/${t}/`) : url);
const TRANSFORMS = ['c_fill,w_900,h_650,q_auto,f_auto', 'c_fill,w_900,h_650,q_auto,f_auto,a_hflip', 'c_fill,w_900,h_650,q_auto,f_auto,e_improve:50', 'c_fill,w_900,h_650,q_auto,f_auto,e_brightness:12'];
let IMAGES = { rooms: [], faces: [] };

function roomPhotos(seed, n = 3) {
  return Array.from({ length: n }, (_, k) => IMAGES.rooms.length
    ? tr(IMAGES.rooms[(seed + k) % IMAGES.rooms.length], TRANSFORMS[(seed + k) % TRANSFORMS.length])
    : `https://picsum.photos/seed/findmystay-${seed}-${k}/900/650`);
}
function facePhoto(i) {
  if (i == null) return '';
  return IMAGES.faces.length ? tr(IMAGES.faces[i % IMAGES.faces.length], 'c_fill,w_500,h_500,g_face,q_auto,f_auto') : `https://i.pravatar.cc/400?img=${(i * 7 + 12) % 70}`;
}

async function loadImages() {
  const cached = await db.collection('demoMeta').doc('images').get();
  if (cached.exists && cached.get('rooms')?.length) { IMAGES = cached.data(); return; }
  const dirs = [path.resolve(__dirname, '../../findmystay/assets/images'), path.resolve(__dirname, '../../app/assets/images'), path.resolve(__dirname, '../assets/images')];
  const dir = dirs.find((d) => fs.existsSync(d));
  if (!dir) { console.log('  ! app images not found – using placeholder photos'); return; }
  try {
    const out = { rooms: [], faces: [] };
    for (const [key, names] of [['rooms', ['property_hero', 'list_1', 'list_2', 'rec_pg', 'home_banner']], ['faces', ['aditi', 'arjun', 'avatar_riya']]]) {
      for (const name of names) {
        const r = await uploadImage(fs.readFileSync(path.join(dir, `${name}.png`)), { public_id: `findmystay/demo/${name}`, overwrite: true });
        out[key].push(r.secure_url);
      }
    }
    IMAGES = out;
    await db.collection('demoMeta').doc('images').set(out);
    console.log('  ✓ uploaded demo photos to Cloudinary');
  } catch (e) {
    console.log(`  ! Cloudinary upload skipped (${e.message}) – using placeholder photos`);
  }
}

async function ensureAuthUser(u) {
  const email = `demo.${u[0].replace('demo', '').toLowerCase()}@findmystay.demo`;
  const base = { email, password: PASSWORD, displayName: u[1], emailVerified: true, disabled: false };
  try { await auth.updateUser(u[0], base); } catch (e) {
    if (e.code === 'auth/user-not-found') await auth.createUser({ uid: u[0], ...base }); else throw e;
  }
  return email;
}

// ------------------------------------------------------------------ seed
async function seed() {
  console.log('Seeding demo data…');
  await loadImages();

  const emails = {};
  for (const [i, u] of USERS.entries()) {
    emails[u[0]] = await ensureAuthUser(u);
    await db.collection('users').doc(u[0]).set({
      name: u[1], email: emails[u[0]], role: u[2], age: u[3], occupation: u[4], city: u[5], area: u[6],
      budgetMin: u[7], budgetMax: u[8], moveIn: u[9], interests: u[10], lookingForFlatmate: u[11],
      photoUrl: facePhoto(u[12]), phone: `99999000${String(i + 1).padStart(2, '0')}`, verified: i % 2 === 0,
      bio: u[11] ? `Hi, I'm ${u[1].split(' ')[0]}! Looking for a friendly, tidy flatmate in ${u[5]}.` : `Property owner in ${u[5]}.`,
      demo: true, createdAt: T(ago(60 - i * 4)),
    });
  }
  console.log(`  ✓ ${USERS.length} demo users`);

  const reviewsByListing = {};
  for (const [i, l] of LISTINGS.entries()) {
    const [id, type, city, locality, title, rent, gender, furnishing, am, rooms, owner, verified, active, description] = l;
    const [lat, lng] = LOC[locality];
    const managed = owner == null;
    const rs = REVIEWS[id] || [];
    reviewsByListing[id] = rs;
    await db.collection('properties').doc(id).set({
      title, type, city, locality, address: `${locality}, ${city}`, description, rent, deposit: managed ? rent : rent * 2,
      gender, furnishing, amenities: [...am].map((c) => AM[c]), photos: roomPhotos(i, 3 + (i % 2)),
      rooms: rooms ? { 'Single Sharing': rooms[0], 'Double Sharing': rooms[1], 'Triple Sharing': rooms[2] } : {},
      contactPhone: managed ? `98765${String(43200 + i)}` : U[owner] ? `99999000${String(USERS.findIndex((x) => x[0] === owner) + 1).padStart(2, '0')}` : '',
      lat: lat + jitter(i, 0), lng: lng + jitter(i, 1), managed, verified, active,
      ownerId: managed ? 'managed' : owner, ownerName: managed ? 'FindMyStay' : U[owner][1], source: managed ? 'admin' : 'user',
      rating: rs.length ? rs.reduce((s, r) => s + r[1], 0) / rs.length : 0, reviewCount: rs.length,
      availableFrom: T(inDays(i % 5 + 1)), createdAt: T(ago(45 - i)), updatedAt: T(ago(i % 7)), demo: true,
    });
    for (const [uid, stars, text, days] of rs) {
      await db.collection('properties').doc(id).collection('reviews').doc(uid).set({ stars, text, name: U[uid][1], at: T(ago(days)) });
    }
  }
  console.log(`  ✓ ${LISTINGS.length} listings (PG, hostel, flat, room) with reviews`);

  for (const [i, p] of POSTS.entries()) {
    const [id, owner, kind, title, description, city, locality, rent, gender, occupation, moveDays, roomSeed, face] = p;
    const [lat, lng] = LOC[locality] || LOC[Object.keys(LOC).find((k) => k.includes(locality))] || [null, null];
    await db.collection('roommatePosts').doc(id).set({
      kind, title, description, city, locality, address: kind === 'have_room' ? `${locality}, ${city}` : '', gender, occupation, rent,
      roomPhotos: kind === 'have_room' ? roomPhotos(roomSeed + 5, 3) : [], selfPhotos: [facePhoto(face)].filter(Boolean),
      lat: lat == null ? null : lat + jitter(i + 3, 0), lng: lng == null ? null : lng + jitter(i + 3, 1),
      moveIn: T(inDays(moveDays)), ownerId: owner, ownerName: U[owner][1], ownerPhoto: facePhoto(U[owner][12]),
      active: true, createdAt: T(ago(10 - i)), demo: true,
    });
  }
  console.log(`  ✓ ${POSTS.length} roommate posts`);

  for (const [id, uid, listing, phone, message, status, days] of ENQUIRIES) {
    await db.collection('enquiries').doc(id).set({
      propertyId: listing, propertyTitle: LISTINGS.find((l) => l[0] === listing)[4], userId: uid, userName: U[uid][1],
      phone, message, status, at: T(ago(days)), demo: true,
    });
  }
  console.log(`  ✓ ${ENQUIRIES.length} enquiries on PG/hostel listings`);

  for (const [id, seeker, listing, days, hour, status, lines] of VISITS) {
    const l = LISTINGS.find((x) => x[0] === listing); const owner = l[10];
    await db.collection('visits').doc(id).set({
      propertyId: listing, propertyTitle: l[4], ownerId: owner, seekerId: seeker, seekerName: U[seeker][1],
      when: T(inDays(days, hour)), status, createdAt: T(ago(1)), demo: true,
    });
    if (await chatIsNew(seeker, owner, listing)) {
      const chatId = await ensureChat(seeker, owner, listing, l[4]);
      await createMessage(seeker, chatId, { type: 'visit', text: 'Visit requested', extra: { visitId: id } });
      for (const [who, text] of lines) await createMessage(who === 'seeker' ? seeker : owner, chatId, { text });
    }
  }
  // a plain roommate chat
  if (await chatIsNew('demoArjun', 'demoPriya', 'directdemo')) {
    const rc = await ensureChat('demoArjun', 'demoPriya', 'directdemo', '');
    await createMessage('demoArjun', rc, { text: 'Hey Priya! Saw we matched 😊 Is your Noida room still open?' });
    await createMessage('demoPriya', rc, { text: 'Hi Arjun! Yes, it is. Want to see it this weekend?' });
  }
  console.log(`  ✓ ${VISITS.length + 1} chats with ${VISITS.length} visit requests`);

  for (const id of ['demoFlat05', 'demoRoom02']) {
    const l = LISTINGS.find((x) => x[0] === id);
    await db.collection('verificationRequests').doc(id).set({ ownerId: l[10], title: l[4], status: 'pending', at: T(ago(1)), demo: true });
  }
  const reports = [['demoRep01', 'property', 'demoFlat02', 'Wrong information', 'demoKabir', 'The price on the call was different from the listing.'], ['demoRep02', 'post', 'demoPost07', 'Spam or fake', 'demoRahul', ''], ['demoRep03', 'user', 'demoVikram', 'Inappropriate content', 'demoNisha', '']];
  for (const [id, type, targetId, reason, by, details] of reports) {
    await db.collection('reports').doc(id).set({ type, targetId, reason, details, by, status: 'open', at: T(ago(2)), demo: true });
  }
  console.log('  ✓ 2 verification requests, 3 open reports');

  const likes = [['demoPriya', 'demoArjun', 'like'], ['demoArjun', 'demoPriya', 'like'], ['demoRiya', 'demoPriya', 'super']];
  for (const [from, to, type] of likes) await db.collection('likes').doc(`${from}_${to}`).set({ from, to, type, at: T(ago(1)), demo: true });
  const notes = [
    ['demoPriya', "It's a match! 🎉", 'You and Arjun Mehta liked each other', 'match', 'demoArjun'],
    ['demoPriya', 'Someone super-liked you ⭐', 'Open Roommates to see who', 'like', ''],
    ['demoSunita', 'New visit request', 'Arjun Mehta wants to visit 2BHK Flat near Metro', 'visit', 'demoVisit01'],
    ['demoSunita', 'New review', 'Riya Verma rated 2BHK Flat near Metro 4★', 'review', 'demoFlat01'],
    ['demoManoj', 'Visit declined', 'You declined a visit to 2BHK Flat with Lake View', 'visit', 'demoVisit03'],
  ];
  for (const [i, [uid, title, body, type, refId]] of notes.entries()) {
    await db.collection('users').doc(uid).collection('notifications').doc(`demoN${i}`).set({ title, body, type, refId, read: i > 3, at: T(ago(i / 4)) });
  }
  console.log('  ✓ matches and notifications');

  if (FOR_EMAIL) await seedForUser(FOR_EMAIL);

  console.log('\nDone ✅  Demo accounts (password: ' + PASSWORD + '):');
  for (const u of USERS) console.log(`  ${emails[u[0]].padEnd(34)} ${u[1]} (${u[11] ? 'looking for a flatmate' : 'property owner'})`);
}

async function seedForUser(email) {
  const rec = await auth.getUserByEmail(email).catch(() => null);
  if (!rec) { console.log(`  ! no account found for ${email} – sign up in the app first, then re-run with --for`); return; }
  const uid = rec.uid;
  const profile = db.collection('users').doc(uid);
  if (!(await profile.get()).exists) await profile.set({ name: rec.displayName || '', email, role: 'student', verified: false, lookingForFlatmate: false, city: 'Delhi NCR', interests: [], budgetMin: 0, budgetMax: 0, createdAt: FV.serverTimestamp() });

  // conversations started BY the demo people (nothing is written in your name)
  const c1 = makeChatId('demoSunita', uid, 'demoFlat01');
  if (await chatIsNew('demoSunita', uid, 'demoFlat01')) {
    await ensureChat('demoSunita', uid, 'demoFlat01', '2BHK Flat near Metro');
    await createMessage('demoSunita', c1, { text: 'Hello! Thanks for your interest in the 2BHK near Sector 62 metro. It is available from next week. Would you like to visit?' });
  }
  if (await chatIsNew('demoRiya', uid, 'directdemo')) {
    const c2 = await ensureChat('demoRiya', uid, 'directdemo', '');
    await createMessage('demoRiya', c2, { text: 'Hi! I saw your profile on FindMyStay. Are you still looking for a flatmate near Mukherjee Nagar?' });
  }
  for (const id of ['demoPg03', 'demoFlat01', 'demoPg05']) {
    const p = (await db.collection('properties').doc(id).get()).data();
    await profile.collection('saved').doc(id).set({ title: p.title, rent: p.rent, locality: p.locality, photo: p.photos[0] || '', savedAt: T(ago(0.1)) });
  }
  const notes = [['Welcome to FindMyStay 👋', 'Explore verified PGs, hostels and flats near you.', 'info', ''], ['New message from Sunita Agarwal', 'Hello! Thanks for your interest in the 2BHK…', 'message', c1], ['Price drop', 'Urban Stay PG now shows an AC room at ₹11,000.', 'info', '']];
  for (const [i, [title, body, type, refId]] of notes.entries()) await profile.collection('notifications').doc(`demoN${i}`).set({ title, body, type, refId, read: false, at: T(ago(i / 6)) });
  await db.collection('demoMeta').doc('seed').set({ forUids: FieldArrayUnion(uid) }, { merge: true });
  console.log(`  ✓ chats, saved homes and notifications added to ${email}`);
}
const FieldArrayUnion = (v) => require('../src/firebase').admin.firestore.FieldValue.arrayUnion(v);

// ------------------------------------------------------------------ clear
async function clear() {
  console.log('Removing demo data…');
  const demoRefs = async (col) => (await db.collection(col).listDocuments()).filter((r) => r.id.startsWith('demo'));
  for (const col of ['properties', 'roommatePosts', 'enquiries', 'visits', 'reports', 'verificationRequests', 'likes']) {
    const refs = await demoRefs(col);
    for (const r of refs) await db.recursiveDelete(r);
    console.log(`  ✓ ${col}: ${refs.length} removed`);
  }
  const forUids = (await db.collection('demoMeta').doc('seed').get()).get('forUids') || [];
  if (FOR_EMAIL) { const r = await auth.getUserByEmail(FOR_EMAIL).catch(() => null); if (r) forUids.push(r.uid); }
  const demoUids = USERS.map((u) => u[0]);
  const chats = new Set();
  for (const uid of demoUids) for (const d of (await db.collection('chats').where('participants', 'array-contains', uid).get()).docs) chats.add(d.ref);
  for (const ref of chats) await db.recursiveDelete(ref);
  console.log(`  ✓ chats: ${chats.size} removed`);
  for (const uid of [...new Set(forUids)]) {
    const mine = db.collection('users').doc(uid);
    for (const r of (await mine.collection('notifications').listDocuments()).filter((x) => x.id.startsWith('demoN'))) await r.delete();
    for (const r of (await mine.collection('saved').listDocuments()).filter((x) => x.id.startsWith('demo'))) await r.delete();
  }
  for (const uid of demoUids) {
    await db.recursiveDelete(db.collection('users').doc(uid));
    await auth.deleteUser(uid).catch(() => {});
  }
  console.log(`  ✓ ${demoUids.length} demo users removed`);
  await db.recursiveDelete(db.collection('demoMeta').doc('seed'));
  await db.recursiveDelete(db.collection('demoMeta').doc('images'));
  console.log('Done ✅  (Cloudinary demo images in the folder findmystay/demo are left in place; delete them in the Cloudinary console if you want.)');
}

(CLEAR ? clear() : seed()).then(() => process.exit(0)).catch((e) => { console.error('\n❌', e.message); process.exit(1); });
