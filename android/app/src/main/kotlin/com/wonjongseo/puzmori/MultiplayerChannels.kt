package com.wonjongseo.puzmori

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.os.Build
import com.google.android.gms.nearby.Nearby
import com.google.android.gms.nearby.connection.*
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.net.Inet4Address
import java.util.ArrayDeque

/** Native discovery only; Dart owns all gameplay and TCP framing. */
internal class LanChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "puzmori/lan")
    private val nsd = activity.getSystemService(Context.NSD_SERVICE) as NsdManager
    private var registration: NsdManager.RegistrationListener? = null
    private var discovery: NsdManager.DiscoveryListener? = null
    private val queue = ArrayDeque<NsdServiceInfo>()
    private val resolved = mutableMapOf<String, String>()
    private var resolving = false
    private var generation = 0
    private var permissionResult: MethodChannel.Result? = null
    private val localPermission = "android.permission.ACCESS_LOCAL_NETWORK"

    private fun needsPermission() = Build.VERSION.SDK_INT >= 37 &&
        activity.applicationInfo.targetSdkVersion >= 37 &&
        activity.checkSelfPermission(localPermission) != PackageManager.PERMISSION_GRANTED

    private fun authorize(result: MethodChannel.Result) {
        if (!needsPermission()) { result.success(null); return }
        if (permissionResult != null) { result.error("busy", "Permission request active", null); return }
        permissionResult = result
        try {
            activity.requestPermissions(arrayOf(localPermission), 7525)
        } catch (e: Exception) {
            permissionResult = null
            result.error("permission", e.message, null)
        }
    }

    fun onPermissions(request: Int, grants: IntArray) {
        if (request != 7525) return
        val result = permissionResult
        permissionResult = null
        if (grants.isNotEmpty() && !needsPermission()) result?.success(null)
        else result?.error("permission", "Local network access denied", null)
    }
    private fun event(method: String, args: Map<String, Any>) = activity.runOnUiThread { channel.invokeMethod(method, args) }

    init {
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "authorize" -> authorize(result)
                    "advertise" -> {
                        stop()
                        val listener = object : NsdManager.RegistrationListener {
                            override fun onServiceRegistered(info: NsdServiceInfo) {}
                            override fun onRegistrationFailed(info: NsdServiceInfo, code: Int) { event("error", mapOf("reason" to "NSD registration: $code")) }
                            override fun onServiceUnregistered(info: NsdServiceInfo) {}
                            override fun onUnregistrationFailed(info: NsdServiceInfo, code: Int) {}
                        }
                        registration = listener
                        nsd.registerService(NsdServiceInfo().apply {
                            serviceName = call.argument<String>("name")!!
                            serviceType = "_puzmori._tcp"
                            port = call.argument<Int>("port")!!
                        }, NsdManager.PROTOCOL_DNS_SD, listener)
                        result.success(null)
                    }
                    "discover" -> {
                        stop()
                        val current = generation
                        val listener = object : NsdManager.DiscoveryListener {
                            override fun onDiscoveryStarted(type: String) {}
                            override fun onStartDiscoveryFailed(type: String, errorCode: Int) { event("error", mapOf("reason" to "NSD discovery: $errorCode")) }
                            override fun onStopDiscoveryFailed(type: String, errorCode: Int) {}
                            override fun onDiscoveryStopped(type: String) {}
                            override fun onServiceFound(service: NsdServiceInfo) {
                                activity.runOnUiThread { if(current==generation) {queue.add(service);resolveNext(current)} }
                            }
                            override fun onServiceLost(service: NsdServiceInfo) {
                                activity.runOnUiThread {
                                    if(current!=generation)return@runOnUiThread
                                    val iterator = queue.iterator()
                                    while (iterator.hasNext()) {
                                        if (iterator.next().serviceName == service.serviceName) iterator.remove()
                                    }
                                    resolved.remove(service.serviceName)?.let {event("lost",mapOf("id" to it))}
                                }
                            }
                        }
                        discovery=listener
                        nsd.discoverServices("_puzmori._tcp",NsdManager.PROTOCOL_DNS_SD,listener)
                        result.success(null)
                    }
                    "stop" -> {stop();result.success(null)}
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {result.error("lan",e.message,null)}
        }
    }
    @Suppress("DEPRECATION")
    private fun resolveNext(current: Int) {
        if(resolving || queue.isEmpty() || current!=generation)return
        resolving=true
        val service = queue.removeFirst()
        try {
            nsd.resolveService(service,object: NsdManager.ResolveListener {
                override fun onResolveFailed(info: NsdServiceInfo, errorCode: Int) {
                    activity.runOnUiThread { if(current==generation){resolving=false;resolveNext(current)} }
                }
                override fun onServiceResolved(info: NsdServiceInfo) {
                    activity.runOnUiThread {
                        if(current!=generation)return@runOnUiThread
                        val addr = if(Build.VERSION.SDK_INT>=34) info.hostAddresses.firstOrNull { it is Inet4Address } else info.host
                        if(addr is Inet4Address) {
                            val id = "${addr.hostAddress}:${info.port}"
                            resolved[service.serviceName]=id
                            event("found",mapOf("id" to id,"name" to info.serviceName))
                        }
                        resolving=false;resolveNext(current)
                    }
                }
            })
        } catch (_: Exception) { resolving=false;resolveNext(current) }
    }
    fun stop() {
        permissionResult?.error("closed", "Permission request canceled", null)
        permissionResult = null
        generation++
        registration?.let { try { nsd.unregisterService(it) } catch (_: Exception) {} }
        discovery?.let { try { nsd.stopServiceDiscovery(it) } catch (_: Exception) {} }
        registration=null;discovery=null;queue.clear();resolved.clear();resolving=false
    }
}

/** Google Nearby Connections star topology, authenticated on both screens. */
internal class NearbyChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel=MethodChannel(messenger,"puzmori/nearby")
    private val client get() = Nearby.getConnectionsClient(activity)
    private val serviceId="com.wonjongseo.puzmori.nearby.v1"
    private val pending=mutableSetOf<String>()
    private var permissionAction: (() -> Unit)? = null
    private var permissionResult: MethodChannel.Result? = null
    private var active=false
    private var generation=0
    private fun event(method:String,args:Map<String,Any>)=activity.runOnUiThread {if(active) channel.invokeMethod(method,args)}
    private val payloadCallback=object:PayloadCallback(){
        override fun onPayloadReceived(endpointId:String,payload:Payload) {
            payload.asBytes()?.let{ if(it.size<=16384)event("message",mapOf("id" to endpointId,"data" to it.toString(Charsets.UTF_8))) }
        }
        override fun onPayloadTransferUpdate(endpointId:String,update:PayloadTransferUpdate) {}
    }
    private fun lifecycle(current:Int)=object:ConnectionLifecycleCallback(){
        override fun onConnectionInitiated(id:String,info:ConnectionInfo) {
            if(!active || current!=generation){client.rejectConnection(id);return}
            if(pending.size>=4){client.rejectConnection(id);return}
            pending.add(id)
            event("verify",mapOf("id" to id,"code" to info.authenticationDigits))
        }
        override fun onConnectionResult(id:String,resolution:ConnectionResolution) {
            if(current!=generation)return
            pending.remove(id)
            if(resolution.status.isSuccess)event("connected",mapOf("id" to id))
            else event("disconnected",mapOf("id" to id))
        }
        override fun onDisconnected(id:String) {if(current==generation)event("disconnected",mapOf("id" to id))}
    }
    private fun permissions(): List<String> = buildList {
        if(Build.VERSION.SDK_INT>=31){
            add(Manifest.permission.BLUETOOTH_SCAN);add(Manifest.permission.BLUETOOTH_ADVERTISE);add(Manifest.permission.BLUETOOTH_CONNECT)
        }
        if(Build.VERSION.SDK_INT>=33) add("android.permission.NEARBY_WIFI_DEVICES")
        else {
            add(Manifest.permission.ACCESS_COARSE_LOCATION)
            if(Build.VERSION.SDK_INT>=29) add(Manifest.permission.ACCESS_FINE_LOCATION)
        }
        if(Build.VERSION.SDK_INT>=37 && activity.applicationInfo.targetSdkVersion>=37)add("android.permission.ACCESS_LOCAL_NETWORK")
    }
    private fun requirePermissions(result:MethodChannel.Result, run:()->Unit) {
        val missing=permissions().filter{activity.checkSelfPermission(it)!=PackageManager.PERMISSION_GRANTED}
        if(missing.isEmpty()){run();return}
        if(permissionResult!=null){result.error("busy","Permission request already active",null);return}
        permissionResult=result;permissionAction=run
        // Android 12 requires coarse and fine to be requested together.
        val request = if (missing.contains(Manifest.permission.ACCESS_FINE_LOCATION))
            (missing + Manifest.permission.ACCESS_COARSE_LOCATION).distinct() else missing
        try {
            activity.requestPermissions(request.toTypedArray(),7524)
        } catch (e: Exception) {
            permissionResult=null;permissionAction=null
            result.error("permission",e.message,null)
        }
    }
    fun onPermissions(request:Int,grants:IntArray){
        if(request!=7524)return
        val run=permissionAction;val result=permissionResult;permissionAction=null;permissionResult=null
        if(grants.isNotEmpty() && permissions().all{activity.checkSelfPermission(it)==PackageManager.PERMISSION_GRANTED})run?.invoke()
        else result?.error("permission","Nearby permission denied",null)
    }
    private fun start(call:MethodCall,result:MethodChannel.Result){
        stop();active=true;val current=generation
        val task=if(call.method=="host"){
            client.startAdvertising(call.argument<String>("name")!!,serviceId,lifecycle(current),AdvertisingOptions.Builder().setStrategy(Strategy.P2P_STAR).build())
        }else{
            client.startDiscovery(serviceId,object:EndpointDiscoveryCallback(){
                override fun onEndpointFound(id:String,info:DiscoveredEndpointInfo){if(current==generation)event("found",mapOf("id" to id,"name" to info.endpointName))}
                override fun onEndpointLost(id:String){if(current==generation)event("lost",mapOf("id" to id))}
            },DiscoveryOptions.Builder().setStrategy(Strategy.P2P_STAR).build())
        }
        task.addOnSuccessListener{result.success(null)}.addOnFailureListener{result.error("nearby",it.message,null)}
    }
    init{
        channel.setMethodCallHandler{call,result->
            try{
                val id=call.argument<String>("id") ?: ""
                when(call.method){
                    "host","discover"->requirePermissions(result){try{start(call,result)}catch(e:Exception){result.error("nearby",e.message,null)}}
                    "join"->client.requestConnection("Puzmori",id,lifecycle(generation)).addOnSuccessListener{result.success(null)}.addOnFailureListener{result.error("join",it.message,null)}
                    "confirm"->{
                        if(!pending.remove(id)){result.success(null)}
                        else {
                            val task=if(call.argument<Boolean>("accept")==true)client.acceptConnection(id,payloadCallback) else client.rejectConnection(id)
                            task.addOnSuccessListener{result.success(null)}.addOnFailureListener{result.error("verify",it.message,null)}
                        }
                    }
                    "send"->{
                        val bytes=call.argument<String>("data")!!.toByteArray(Charsets.UTF_8)
                        if(bytes.size>16384)result.error("packet","Too large",null)
                        else client.sendPayload(id,Payload.fromBytes(bytes)).addOnSuccessListener{result.success(null)}.addOnFailureListener{result.error("send",it.message,null)}
                    }
                    "disconnect"->{client.disconnectFromEndpoint(id);result.success(null)}
                    "stop"->{stop();result.success(null)}
                    else->result.notImplemented()
                }
            }catch(e:Exception){result.error("nearby",e.message,null)}
        }
    }
    fun stop(){
        active=false;generation++;pending.clear()
        try{client.stopAdvertising();client.stopDiscovery();client.stopAllEndpoints()}catch(_:Exception){}
        permissionResult?.error("closed","Permission request canceled",null)
        permissionResult=null;permissionAction=null
    }
}
