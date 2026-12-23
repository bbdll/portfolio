const store = require('./store');
const notice = '/dmall mesajlarını kapatmak için botun DM’sinde /dmdisable kullanabilirsin. 5v5 çağrıları ve görev bildirimleri açık kalır. Yeniden açmak için /dmenable.';
const disabled = id => store.user(id).dmDisabled === true;
function setDisabled(id, value) {
 store.user(id).dmDisabled = value;
 store.flush();
}
async function send(recipient, payload) {
 if (disabled(recipient.id)) throw Object.assign(Error('Kullanıcı /dmall mesajlarını kapattı.'), { code: 'DM_DISABLED' });
 return recipient.send({ ...payload, content: [payload.content, notice].filter(Boolean).join('\n\n') });
}
module.exports = { disabled, setDisabled, send, notice };
