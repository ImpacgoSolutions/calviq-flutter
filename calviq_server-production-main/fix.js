const fs = require('fs');
let code = fs.readFileSync('server.js', 'utf8');
let fixed = 0;

const lines = code.split('\n');
let inRoute = false;
let hasClient = false;
let braceCount = 0;
let routeLines = [];
const result = [];

for (let i = 0; i < lines.length; i++) {
  const line = lines[i];
  
  if (inRoute === false) {
    if (/app\.(get|post|put|patch|delete)\(/.test(line) && /verifyToken|verifySuperAdminToken/.test(line)) {
      inRoute = true;
      hasClient = false;
      braceCount = 0;
      routeLines = [line];
      for (const ch of line) { if (ch==='{') braceCount++; if (ch==='}') braceCount--; }
    } else {
      result.push(line);
    }
  } else {
    routeLines.push(line);
    for (const ch of line) { if (ch==='{') braceCount++; if (ch==='}') braceCount--; }
    if (/pool\.connect\(\)|getClientDb\(/.test(line)) hasClient = true;
    
    if (braceCount <= 0 && routeLines.length > 1) {
      inRoute = false;
      if (hasClient === false) {
        routeLines = routeLines.map(l => {
          if (/await client\.query\(/.test(l)) {
            fixed++;
            return l.replace(/await client\.query\(/g, 'await pool.query(');
          }
          return l;
        });
      }
      result.push(...routeLines);
      routeLines = [];
    }
  }
}
result.push(...routeLines);
fs.writeFileSync('server.js', result.join('\n'));
console.log('Fixed ' + fixed + ' lines');
