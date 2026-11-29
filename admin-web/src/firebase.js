import { initializeApp } from 'firebase/app';
import { getAuth } from 'firebase/auth';

const app = initializeApp({
 apiKey: "AIzaSyDxK_l81PVMAs48VeYNJvCBhsOYHmSd4e4",
  authDomain: "findmystay-c7138.firebaseapp.com",
  projectId: "findmystay-c7138",
  storageBucket: "findmystay-c7138.firebasestorage.app",
  appId: "1:736220587117:web:adef809c1fc348fe91cb64",
});
export const auth = getAuth(app);
