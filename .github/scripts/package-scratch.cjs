const fs = require('fs');
const Packager = require(require('path').resolve('.ci-tools/node_modules/@turbowarp/packager'));
(async () => {
 const project = await Packager.loadProject(fs.readFileSync('scratch/Alchemy-1.0.sb3'));
 const p = new Packager.Packager();
 p.project = project;
 p.options.target = 'html';
 p.options.app.windowTitle = 'Alchemy 1.0';
 p.options.app.packageName = 'alchemy-scratch';
 p.options.autoplay = true;
 p.options.controls.fullscreen.enabled = true;
 p.options.controls.greenFlag.enabled = true;
 p.options.controls.stopAll.enabled = true;
 p.options.custom.js = 'window.alchemyVM = vm;';
 const result = await p.package();
 fs.writeFileSync('scratch/Alchemy-1.0.html', result.data);
 console.log('Scratch standalone HTML', result.data.length);
})().catch(e=>{console.error(e);process.exit(1)});
