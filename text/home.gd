extends RefCounted
## The houses one can enter: "<house>.name" is said on the first visit, "<house>.<n>" belongs to the mark look_<n> of its room
## ("<house>.<n>.2" follows it). Where a world has the same house more than once, "<house>_2.<n>" are the words of the second one,
## "<house>_3.<n>" of the third, in the order in which its story puts them there; what they lack is taken from "<house>".

const LINES := {
	"observatory.name": ["衡的观星台", "Heng's observatory"],
	"observatory.1": ["桌上摊着一本册子。今年春天那页写着：北边的星又晃了，约半息。旁边画了一张桌子，又涂掉了。", "A notebook lies open. This spring's page says: the northern stars shook again, half a breath. Beside it someone has drawn a table, and crossed it out."],
	"observatory.2": ["钟停在十点零九分。底下压着字条：它走的时候，我总觉得外面有谁在跟着数。", "The clock has stopped at nine minutes past ten. A note under it: While it ran, I kept thinking someone outside was counting along."],
	"observatory.3": ["五只木盒，小的装得进大的。最小的那只打不开。摇一摇，里面有水声。", "Five wooden boxes, each made to fit into the next. The smallest won't open. Shake it, and you hear water."],
	"observatory.4": ["七只罐子，六只写着「茶」，一只写着「水」。写「水」的那只，装的是茶。", "Seven jars. Six are marked tea and one is marked water. The one marked water holds tea."],
	"observatory.5": ["镜筒对着天上的绳子。看得见它的纹路，一股一股拧着，每一股都比山粗。", "The tube points at the rope in the sky. You can see how it is laid, strand over strand, each of them thicker than the mountain."],
}
