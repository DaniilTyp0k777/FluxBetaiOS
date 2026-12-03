const path = require('path');
const Datastore = require('nedb-promises');

const dataDir = (() => {
  const envDir = (process.env.DATA_DIR || '').toString().trim();
  if (envDir) return envDir;
  // Render persistent disk default mount path
  if ((process.env.RENDER || '').toString().trim()) return '/var/data';
  return __dirname;
})();

function createStore(filename) {
  return Datastore.create({
    filename: path.join(dataDir, filename),
    autoload: true,
  });
}

const users = createStore('db.users.nedb');
const sessions = createStore('db.sessions.nedb');
const gifts = createStore('db.gifts.nedb');
const giftStocks = createStore('db.giftStocks.nedb');
const messages = createStore('db.messages.nedb');

users.ensureIndex({ fieldName: 'username', unique: true, sparse: true });
users.ensureIndex({ fieldName: 'email', unique: true, sparse: true });
sessions.ensureIndex({ fieldName: 'token', unique: true });
gifts.ensureIndex({ fieldName: 'toUserId' });
gifts.ensureIndex({ fieldName: 'ts' });
giftStocks.ensureIndex({ fieldName: 'giftId', unique: true });
messages.ensureIndex({ fieldName: 'ts' });
messages.ensureIndex({ fieldName: 'fromUserId' });
messages.ensureIndex({ fieldName: 'toUserId' });

module.exports = {
  users,
  sessions,
  gifts,
  giftStocks,
  messages,
};
