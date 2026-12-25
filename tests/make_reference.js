// יוצר reference.json מהספרייה hebcal (getBirthdayOrAnniversary). הרצה: node tests/make_reference.js <hebcal-core.min.js>
const vm = require('vm'), fs = require('fs'), path = require('path');
const ctx = { window: {}, console, Intl }; ctx.globalThis = ctx; ctx.self = ctx.window;
vm.createContext(ctx); vm.runInContext(fs.readFileSync(process.argv[2], 'utf8'), ctx);
const H = ctx.hebcal || ctx.window.hebcal, HD = H.HDate;
// מספר החודש אצל Foundation: תשרי=1, אדר א׳=6, אדר/אדר ב׳=7, ניסן=8 ... אלול=13
const fm = (m, y) => (m >= 7 && m <= 11) ? m - 6 : m <= 6 ? m + 7 : (m === 12 && HD.isLeapYear(y)) ? 6 : 7;
const iso = d => d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
const origins = [];
const add = (d, m, y) => { if (d <= HD.daysInMonth(m, y)) origins.push([d, m, y]); };
for (let y = 5750; y <= 5790; y++) {
  add(30, 8, y); add(30, 9, y); add(30, 11, y); add(1, 12, y); add(29, 12, y); add(30, 12, y);
  if (HD.isLeapYear(y)) { add(1, 13, y); add(29, 13, y); }
  add(15, 1 + (y % 6), y);
}
const out = [];
for (const [d, m, y] of origins) for (let t = y + 1; t <= y + 20; t++) {
  const g = H.HebrewCalendar.getBirthdayOrAnniversary(t, new HD(d, m, y));
  if (g) out.push([d, fm(m, y), y, t, iso(new HD(g).greg())]);
}
fs.writeFileSync(path.join(__dirname, '..', 'UnitTests', 'reference.json'), JSON.stringify(out));
console.log(out.length, 'cases');
