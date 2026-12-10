// =====================================================================
//  Runs steps 1 to 7 one after the other, on the images in macro_steps/images.
//  Plugins > Macros > Run... and select this file: it asks nothing.
//  Each step writes its images and values in step_N/output.
// =====================================================================
root = "";
mp = getInfo("macro.filepath");
if (mp != "" && mp != "null") root = File.getParent(mp);
if (root == "" || !File.isDirectory(root + File.separator + "images"))
    root = getDirectory("Choose the macro_steps folder");
if (!endsWith(root, File.separator)) root = root + File.separator;
t0 = getTime();
for (s = 1; s <= 7; s++) {
    print("Step " + s + "...");
    runMacro(root + "step_" + s + File.separator + "step_" + s + ".ijm", root);
}
print("Done: 7 steps in " + d2s((getTime() - t0) / 1000, 0) + " seconds.");
