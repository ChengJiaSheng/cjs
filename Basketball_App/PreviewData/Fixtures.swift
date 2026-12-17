import SwiftUI
import MapKit

let nearbyCourts = [
    Court(id:0,name:"滨江公园篮球场",price:"免费",type:"室外",hours:"06:00 – 22:00",entry:"从东门沿江边步道向北走 100 米",features:"2 个全场  ·  塑胶地面  ·  夜间照明",point:.init(latitude:31.188,longitude:121.456)),
    Court(id:1,name:"西岸篮球馆",price:"¥35/次",type:"室内",hours:"10:00 – 23:00",entry:"运动中心南门，乘电梯至二楼",features:"3 个全场  ·  木地板  ·  更衣室",point:.init(latitude:31.1939,longitude:121.4605)),
    Court(id:2,name:"龙华街区球场",price:"待核实",type:"室外",hours:"开放时间待核实",entry:"社区健身区北入口",features:"1 个半场  ·  水泥地面",point:.init(latitude:31.1949,longitude:121.4525))
]

// An out-of-town note uses the same detail route, but isn't a nearby map or matching candidate.
let courts = nearbyCourts + [
    Court(id: 3, name: "玉林球场", price: "待核实", type: "室外", hours: "开放时间待核实",
          entry: "成都 · 玉林街区", features: "树荫半场", point: .init(latitude: 30.628, longitude: 104.057), city: "成都")
]

let names=["小周","阿凯","林可","大熊"]


let clubNames=["滨江夜篮球友群","西岸篮球俱乐部"]

let styles=["左手突破 · 爱传球","擅长空切 · 乐意带新人","视野好 · 防守干净","篮板扎实 · 爱挡拆"]
let bio=["后卫 · 176 cm · 68 kg","前锋 · 185 cm · 78 kg","后卫 · 172 cm · 62 kg","中锋 · 193 cm · 92 kg"]
let grades=["B","A","S","C"]
