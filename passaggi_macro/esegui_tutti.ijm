// =====================================================================
//  Esegue gli step da 1 a 7 uno dopo l'altro, sulle immagini di passaggi_macro/immagini.
//  Plugins > Macros > Run... e selezionare questo file: non chiede niente.
//  Ogni step scrive le sue immagini e i suoi valori in step_N/output.
// =====================================================================
root = "";
mp = getInfo("macro.filepath");
if (mp != "" && mp != "null") root = File.getParent(mp);
if (root == "" || !File.isDirectory(root + File.separator + "immagini"))
    root = getDirectory("Scegli la cartella passaggi_macro");
if (!endsWith(root, File.separator)) root = root + File.separator;
t0 = getTime();
for (s = 1; s <= 7; s++) {
    print("Step " + s + "...");
    runMacro(root + "step_" + s + File.separator + "step_" + s + ".ijm", root);
}
print("Fatto: 7 step in " + d2s((getTime() - t0) / 1000, 0) + " secondi.");
