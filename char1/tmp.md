

属性:
质量
体积
摩擦
弹性


事件:
碰撞，
毁坏，
加速，
起跳，
越过，
滞空,
接触等


动作:动作本身也是事件
->属性改变
->触发事件


遗物:
监听事件,将效果推送队列





队列:
任意事件的队列,

接受与处理事件
只做:
1.取出事件
2.广播事件
3.处理事件
```
while not queue.is_empty():
	var event = queue.pop_front()
	for listener in listeners:
		listener.on_event(event)
```

事件 event:
{
	"type": &"collision",
	"data": {}
}

事件被抛出的时候,如果需要处理,才会处理


