import { execFileSync } from 'node:child_process';
import { cpSync, mkdirSync, rmSync } from 'node:fs';

execFileSync(process.execPath, ['tests.js'], { stdio: 'inherit' });
rmSync('dist', { recursive: true, force: true });
mkdirSync('dist');
for (const file of ['index.html', 'styles.css', 'app.js', 'admin.html', 'admin.js']) {
  cpSync(file, 'dist/' + file);
}
console.log('Demo assets prepared for deployment');
