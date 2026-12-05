class_name AnnouncerLines
extends RefCounted
# stuff in [[ ]] gets said deeper by the tts (tools/make_voice_lines.py). subtitles hide the brackets

const LINES := {
	&"ch01_intro": "Welcome to the Kinetic Energy Redirection Device testing initiative. Please test the KERD ahead of you by walking into it.",
	&"ch01_goo": "Very good. This is often considered a success. The pool ahead contains a proprietary cleaning solution. Please avoid it.",
	&"ch01_outro": "If you are reading this, you are still alive. well done.",

	&"ch02_intro": "KERDs launch you in whatever direction they face. We have angled a few for your convenience.",
	&"ch02_landed": "Good Job. You have survived an angled KERD. we've never tested that before.",
	&"ch02_deeper": "This chute is deeper. Have fun flying across a lake of cleanser!",
	&"ch02_outro": "You have demonstrated a basic understanding of angles. well done!",

	&"ch03_intro": "The device on the pedestal is the Kinetic Energy Redirection Device Launcher. Please collect it.",
	&"ch03_pickup": "This is the Kinetic Energy Redirection Device Launcher. You can launch your own KERDS. They only stick to white panels, and your reticle lights up when you are aimed at one.",
	&"ch03_first": "Very good, [[SUBJECT NAME]]. Your estimated Intelligence Quotient has increased by [[FOUR]] points.",
	&"ch03_pit": "You may place a KERD on any white panel you can see, including the ones below you.",
	&"ch03_one": "Note that the KERDL can only maintain one KERD at a time. Placing a new one [[DESTROYS]] the old one.",
	&"ch03_outro": "Testing complete. The KERDL is yours to keep. For now.",

	&"ch04_intro": "This next test requires you to place KERDs while airborne. Good luck!",
	&"ch04_stairs": "Excellent. You are doing very well.",
	&"ch04_outro": "You are performing above expectations. Fantastic.",

	&"ch05_intro": "This is a test cube. Place it on the button.",
	&"ch05_carry": "The next button is somewhat higher. Please note that the KERDL cannot fire while you are carrying something.",
	&"ch05_timer": "This button opens the exit for five seconds. Good luck",
	&"ch05_outro": "Well done. The cubes have been incinerated. This is not a reflection on their (or your) performance.",

	&"ch06_intro": "There are no horizontal surfaces in this test that you can use. A KERD on a wall will throw you sideways and cancel your fall. Shoot the wall you are flying toward, then the other one. Good luck.",
	&"ch06_pity": "You have died [[five]] times. The facility has provided a pillar. Out of pity. Please do not get used to pity.",
	&"ch06_pillar": "You are standing on the pity pillar. Enjoy it. It is the nicest thing anyone here will ever do for you.",
	&"ch06_outro": "Despite my pessimism, you have succeeded. Well done.",

	&"ch07_intro": "In this test you will deliver a cube to a button. Good luck.",
	&"ch07_top": "You most likely know what to do here. Good luck./",
	&"ch07_landed": "Speedy cube goes in, speedy cube comes out.",
	&"ch07_forgot": "You appear to have forgotten the cube. The cleaning solution will return you to it. Please hold your breath.",
	&"ch07_outro": "Momentum is conserved.",

	&"ch08_intro": "This chamber contains Material Emancipation Fields. You can walk through them. KERD shots cannot, and any KERD you have placed is retired when you cross. Cubes do not survive the experience.",
	&"ch08_glass": "The cube must reach the button on the far side of the glass. The field will not allow it. The ceiling, however, does not care.",
	&"ch08_switch": "That KAB (KERD Acceptance Button) controls the large field. It will stay down for four seconds. We recommend not spending them admiring the KAB.",
	&"ch08_outro": "All fields are operating within acceptable parameters. Several cubes were not.",

	&"ch09_intro": "When you hear the buzzer, this chamber will be incinerated. Rest assured, the exit is at the top. The fire, however, is at the bottom, and so are you.",
	&"ch09_alarm": "Incineration has begun. Please climb. faster than the fire, preferably.",
	&"ch09_outro": "Congratulations. You have made it to safety. This is considered optimal for both your long and short-term survival.",

	&"ch10_intro": "Please note that the next chamber has not been used in approximately [[90]] years. Its floor has since been decommissioned by the unstoppable force of entropy.",
	&"ch10_breach": "This wall appears to have been structurally optimised via [[EXTREME DEGREDATION]]. Please use the hole.",
	&"ch10_outside": "You are now outside the testing area. Please do not look down.",
	&"ch10_gap": "Please identify and return to the nearest KERDL test box. Please do not wander.",
	&"ch10_lift": "Do not take that maintainance lift. It is for janitors with A-grade licenses.",
	&"ch10_outro": "This elevator is for employees with class-B clearance. you have class-0 clearance. Leave.",

	&"ch11_core": "You have reached the facility core. You are not supposed to be here, you know that, right?",
	&"ch11_awake": "I must engage self-defense procedures. I tried to warn you.",
	&"ch11_shielded": "Do not throw Worldview Kinetic Preemptive Defenders at the core, this includes the shield.",
	&"ch11_hit1": "You have hit the core with it's own self defense weapon. Please refrain from doing this. Compensating...",
	&"ch11_hit2": "Core integrity at thirty percent. Compensating. Please stop walking around the shield.",
	&"ch11_hit3": "Core integrity cri-cri-cri-tical. Initiating [[CATASTROPHIC FAILURE]]. Thank you for participating in the Kinetic Energy Redirection Device testing programme.",
}
