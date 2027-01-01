// Le cœur de lave bat : deux coups, puis il se repose. De 0 à 1.
float beat(float time) {
	float t = fract(time / 1.5) * 1.5;
	float one = (t - 0.16) / 0.09;
	float two = (t - 0.44) / 0.10;
	return exp(-one * one) + 0.65 * exp(-two * two);
}
