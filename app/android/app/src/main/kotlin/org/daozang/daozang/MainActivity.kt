package org.daozang.daozang
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.app.Activity
import java.io.File
class MainActivity : FlutterActivity() {
    private var response: MethodChannel.Result? = null
    private var file: File? = null
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "daozang/export").setMethodCallHandler { call, result ->
            if (call.method == "prepare") {
                Thread {
                    try {
                        val dest = File(filesDir,"library-1.sqlite")
                        if (!dest.exists()) {
                            val tmp = File(filesDir,"library-1.part")
                            assets.open("flutter_assets/assets/library.sqlite").use { input ->
                                tmp.outputStream().use { out -> input.copyTo(out,262144) }
                            }
                            check(tmp.renameTo(dest)) { "书库写入失败" }
                        }
                        runOnUiThread { result.success(filesDir.absolutePath) }
                    } catch(e:Exception) {runOnUiThread { result.error("init",e.message,null) }}
                }.start()
                return@setMethodCallHandler
            }
            if (call.method == "cache") {result.success(cacheDir.absolutePath);return@setMethodCallHandler}
            if (call.method != "save") { result.notImplemented(); return@setMethodCallHandler }
            if(response!=null){ result.error("busy","正在导出",null);return@setMethodCallHandler }
            val src = File(call.argument<String>("path")!!)
            response = result
            file = src
            try {
                startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = if (src.extension=="pdf") "application/pdf" else "text/plain"
                    putExtra(Intent.EXTRA_TITLE,src.name)
                },203)
            } catch(e:Exception){response=null;result.error("save",e.message,null)}
        }
    }
    @Deprecated("Activity result")
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?){
        if(requestCode!=203){super.onActivityResult(requestCode,resultCode,data);return}
        val reply=response?:return
        response=null
        val src=file!!
        val uri=data?.data
        if(resultCode!=Activity.RESULT_OK||uri==null){reply.success(false);return}
        Thread {
            try{
                val stream=contentResolver.openOutputStream(uri,"wt")?:error("无法写入")
                stream.use { out -> src.inputStream().use { it.copyTo(out) } }
                runOnUiThread { reply.success(true) }
            }catch(e:Exception){runOnUiThread { reply.error("save",e.message,null) }}
        }.start()
    }
}
