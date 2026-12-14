const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { assertFails, assertSucceeds, initializeTestEnvironment } = require('@firebase/rules-unit-testing');
const {
  collection, doc, getCountFromServer, getDoc, getDocs,
  increment, limit, orderBy, query, runTransaction, serverTimestamp, setDoc,
  Timestamp, updateDoc, where, writeBatch,
} = require('firebase/firestore');

async function testRules(rulesPath, strict) {
  if (!process.env.FIRESTORE_EMULATOR_HOST) {
    throw new Error('Start the local Firestore emulator before running this test.');
  }

  const env = await initializeTestEnvironment({
    projectId: 'demo-quiz-arena-day8',
    firestore: { rules: readFileSync(rulesPath, 'utf8') },
  });
  const db = (uid) => env.authenticatedContext(uid).firestore();
  const createdAt = Timestamp.fromMillis(1700000000000);
  const alice = db('alice');
  const bob = db('bob');
  const guest = db('guest');
  const week = '2026-W50';
  const user = (firestore, uid) => doc(firestore, 'users', uid);
  const nickname = (firestore, name) => doc(firestore, 'nicknames', name);
  const entry = (firestore, uid) => doc(firestore, 'leaderboards', week, 'entries', uid);
  const result = (firestore, gameId, uid) => doc(firestore, 'results', gameId + '_' + uid);
  const challenge = (firestore) => doc(firestore, 'challenges', 'match');
  const profileData = (name) => ({
    nickname: name, nicknameLower: name.toLowerCase(), totalPoints: 0, createdAt: serverTimestamp(),
  });

  function createProfile(firestore, uid, name, data = profileData(name)) {
    const batch = writeBatch(firestore);
    batch.set(nickname(firestore, name.toLowerCase()), { uid });
    batch.set(user(firestore, uid), data);
    return batch.commit();
  }

  function addPoints(transaction, firestore, uid, name, points) {
    transaction.update(user(firestore, uid), { totalPoints: increment(points) });
    transaction.set(entry(firestore, uid), { nickname: name, points: increment(points) }, { merge: true });
  }

  function resultData(uid, mode, points, outcome, timeMs) {
    return {
      uid, mode, points, outcome, timeMs, category: null, difficulty: null,
      correct: 1, totalQuestions: 1, bestStreak: 1, createdAt: serverTimestamp(),
    };
  }

  function reserveProfile(firestore, uid, name) {
    return runTransaction(firestore, async (transaction) => {
      const reservationRef = nickname(firestore, name.toLowerCase());
      const profileRef = user(firestore, uid);
      const reservation = await transaction.get(reservationRef);
      const profile = await transaction.get(profileRef);
      if (reservation.exists() && reservation.data().uid !== uid) {
        throw new Error('Nickname already reserved');
      }
      if (!reservation.exists()) transaction.set(reservationRef, { uid });
      if (!profile.exists()) transaction.set(profileRef, profileData(name));
    });
  }

  try {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (context) => {
      const admin = context.firestore();
      await setDoc(user(admin, 'guest'), { totalPoints: 90, createdAt, legacyFlag: true });
      await setDoc(user(admin, 'legacy'), { nickname: 'Legacy', nicknameLower: 'legacy' });
    });

    await assertSucceeds(getDoc(nickname(env.unauthenticatedContext().firestore(), 'alice')));
    await assertSucceeds(createProfile(alice, 'alice', 'Alice'));
    await assertSucceeds(createProfile(bob, 'bob', 'Bob'));
    const legacy = db('legacy');
    await assertSucceeds(updateDoc(user(legacy, 'legacy'), { totalPoints: increment(20) }));
    assert.equal((await getDoc(user(legacy, 'legacy'))).data().totalPoints, 20);

    await assertSucceeds(getDoc(user(alice, 'bob')));
    await assertSucceeds(getDocs(query(collection(alice, 'users'), where('nicknameLower', '==', 'bob'), limit(1))));
    await assertSucceeds(getDocs(query(collection(alice, 'users'), orderBy('totalPoints', 'desc'), limit(50))));
    await assertSucceeds(getCountFromServer(query(collection(alice, 'users'), where('totalPoints', '>', 0))));
    await assertSucceeds(getDoc(entry(alice, 'alice')));
    await assertSucceeds(getDocs(query(collection(alice, 'leaderboards', week, 'entries'), orderBy('points', 'desc'))));
    await assertSucceeds(getCountFromServer(query(collection(alice, 'leaderboards', week, 'entries'), where('points', '>', 0))));

    const solo = () => runTransaction(alice, async (transaction) => {
      const score = await transaction.get(result(alice, 'solo', 'alice'));
      if (score.exists()) return;
      const profile = await transaction.get(user(alice, 'alice'));
      transaction.set(result(alice, 'solo', 'alice'), resultData('alice', 'solo', 120, null, 12000));
      addPoints(transaction, alice, 'alice', profile.data().nickname, 120);
    });
    await assertSucceeds(solo());
    await assertSucceeds(solo());
    await assertSucceeds(getDocs(query(
      collection(alice, 'results'), where('uid', '==', 'alice'), orderBy('createdAt', 'desc'),
    )));

    await assertSucceeds(setDoc(challenge(alice), {
      players: ['alice', 'bob'], status: 'pending', fromUid: 'alice', toUid: 'bob',
      fromNickname: 'Alice', toNickname: 'Bob', scores: {}, winnerUid: null,
      createdAt: serverTimestamp(), completedAt: null, category: null, difficulty: null,
      questions: [{
        text: 'What is two plus two?', category: 'Math', difficulty: 'easy',
        correctAnswer: '4', incorrectAnswers: ['1', '2', '3'],
      }],
    }));
    await assertSucceeds(getDocs(query(collection(bob, 'challenges'), where('players', 'array-contains', 'bob'))));
    await assertSucceeds(runTransaction(bob, async (transaction) => {
      await transaction.get(challenge(bob));
      transaction.update(challenge(bob), { status: 'accepted' });
    }));
    await assertSucceeds(runTransaction(alice, async (transaction) => {
      await transaction.get(challenge(alice));
      transaction.set(result(alice, 'match', 'alice'), {
        ...resultData('alice', 'challenge', 140, null, 4000),
        challengeId: 'match', opponentUid: 'bob', opponentNickname: 'Bob',
      });
      transaction.update(challenge(alice), {
        'scores.alice': { points: 140, correct: 1, timeMs: 4000, submittedAt: serverTimestamp() },
      });
    }));
    await assertSucceeds(runTransaction(bob, async (transaction) => {
      const match = await transaction.get(challenge(bob));
      const otherPoints = match.data().scores.alice.points;
      transaction.update(result(bob, 'match', 'alice'), { outcome: 'win' });
      transaction.set(result(bob, 'match', 'bob'), {
        ...resultData('bob', 'challenge', 130, 'loss', 8000),
        challengeId: 'match', opponentUid: 'alice', opponentNickname: 'Alice',
      });
      transaction.update(challenge(bob), {
        'scores.bob': { points: 130, correct: 1, timeMs: 8000, submittedAt: serverTimestamp() },
        status: 'completed', winnerUid: 'alice',
        completedAt: serverTimestamp(),
      });
      addPoints(transaction, bob, 'bob', 'Bob', 130);
      addPoints(transaction, bob, 'alice', 'Alice', otherPoints);
    }));
    assert.equal((await getDoc(user(alice, 'alice'))).data().totalPoints, 260);
    assert.equal((await getDoc(entry(alice, 'alice'))).data().points, 260);
    assert.equal((await getDoc(user(bob, 'bob'))).data().totalPoints, 130);
    assert.equal((await getDoc(entry(bob, 'bob'))).data().points, 130);
    assert.equal((await getDoc(result(alice, 'match', 'alice'))).data().outcome, 'win');

    if (strict) {
      const completion = writeBatch(guest);
      completion.set(nickname(guest, 'guestchamp'), { uid: 'guest' });
      completion.update(user(guest, 'guest'), { nickname: 'GuestChamp', nicknameLower: 'guestchamp' });
      await assertSucceeds(completion.commit());
      const saved = (await getDoc(user(guest, 'guest'))).data();
      assert.equal(saved.totalPoints, 90);
      assert.ok(saved.createdAt.isEqual(createdAt));
      assert.equal(saved.legacyFlag, true);

      await assertSucceeds(reserveProfile(guest, 'guest', 'GuestChamp'));
      assert.deepEqual((await getDoc(user(guest, 'guest'))).data(), saved);
      const attempts = await Promise.allSettled([
        reserveProfile(db('one'), 'one', 'SameName'),
        reserveProfile(db('two'), 'two', 'samename'),
      ]);
      assert.equal(attempts.filter((attempt) => attempt.status === 'fulfilled').length, 1);
      const rejected = attempts.find((attempt) => attempt.status === 'rejected');
      assert.match(rejected.reason.message, /Nickname already reserved/);
      const loser = attempts[0].status === 'rejected' ? 'one' : 'two';
      assert.equal((await getDoc(user(db(loser), loser))).exists(), false);

      const outsider = db('outsider');
      await assertFails(setDoc(user(outsider, 'outsider'), profileData('Outside')));
      await assertFails(setDoc(nickname(outsider, 'unrelated'), { uid: 'outsider' }));
      await assertFails(setDoc(nickname(outsider, 'alice'), { uid: 'outsider' }));
      await assertFails(createProfile(outsider, 'outsider', 'No'));
      await assertFails(createProfile(outsider, 'outsider', 'Bad-Name'));
      await assertFails(createProfile(outsider, 'outsider', 'Outside', { ...profileData('Outside'), nicknameLower: 'mismatch' }));
      await assertFails(createProfile(outsider, 'outsider', 'Outside', { ...profileData('Outside'), totalPoints: 50 }));
      await assertFails(createProfile(outsider, 'outsider', 'Outside', { ...profileData('Outside'), createdAt }));
      await assertFails(updateDoc(user(alice, 'alice'), { createdAt }));
      await assertFails(updateDoc(user(alice, 'alice'), { extraField: true }));
      await assertFails(updateDoc(user(alice, 'alice'), { nickname: 'ALICE' }));
      await assertFails(updateDoc(user(alice, 'alice'), { totalPoints: 0 }));
      await assertFails(updateDoc(user(bob, 'alice'), { nickname: 'Other' }));
      const rename = writeBatch(alice);
      rename.set(nickname(alice, 'newname'), { uid: 'alice' });
      rename.update(user(alice, 'alice'), { nickname: 'NewName', nicknameLower: 'newname' });
      await assertFails(rename.commit());
    }
    console.log(strict ? 'Profile restrictions and gameplay compatibility passed.' : 'Current rules gameplay baseline passed.');
  } finally {
    await env.cleanup();
  }
}

const rulesPath = process.argv[2] || 'firestore.rules';
testRules(rulesPath, !process.argv.includes('--baseline')).catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
