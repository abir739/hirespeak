import '../models/question.dart';

class QuestionSeed {
  const QuestionSeed._();

  static const List<Question> questions = [
    Question(
      id: 'q_hr_01',
      text: 'Tell me about yourself.',
      type: QuestionType.hr,
      roles: ['Frontend', 'Backend', 'Mobile', 'Full Stack'],
      modelAnswer:
          'Sure. I’m a software developer with a focus on building reliable products. In my last role, I worked on a web platform where I improved performance and shipped features end-to-end. I enjoy collaborating with cross-functional teams, and I’m currently looking for a role where I can grow in system design and take more ownership.',
      keywords: ['software developer', 'last role', 'improved', 'shipped', 'collaborating', 'ownership'],
      difficulty: 1,
    ),
    Question(
      id: 'q_hr_02',
      text: 'What are your strengths and weaknesses?',
      type: QuestionType.hr,
      roles: ['Frontend', 'Backend', 'Mobile', 'Full Stack'],
      modelAnswer:
          'My strengths are communication and consistency. I like to clarify requirements early and deliver in small iterations. As for a weakness, I used to spend too long polishing. I’ve improved by timeboxing and asking for feedback earlier.',
      keywords: ['strengths', 'communication', 'iterations', 'weakness', 'timeboxing', 'feedback'],
      difficulty: 1,
    ),
    Question(
      id: 'q_beh_01',
      text: 'Tell me about a time you handled a conflict in a team.',
      type: QuestionType.behavioural,
      roles: ['Frontend', 'Backend', 'Mobile', 'Full Stack'],
      modelAnswer:
          'In a previous project, two teammates disagreed on an implementation approach. I suggested we list constraints, compare options, and pick criteria like performance and maintainability. We ran a small spike, reviewed results together, and aligned on a solution. The key was focusing on the goal, not the person.',
      keywords: ['constraints', 'options', 'criteria', 'spike', 'maintainability', 'aligned'],
      difficulty: 2,
    ),
    Question(
      id: 'q_tech_01',
      text: 'Walk me through a project you’re proud of.',
      type: QuestionType.tech,
      roles: ['Frontend', 'Backend', 'Mobile', 'Full Stack'],
      modelAnswer:
          'One project I’m proud of is a feature that reduced user drop-off during onboarding. I started by analyzing funnel metrics, then redesigned the flow and implemented tracking. After launching, completion rate increased significantly. I learned to combine product thinking with technical execution.',
      keywords: ['project', 'proud', 'metrics', 'tracking', 'launching', 'product thinking'],
      difficulty: 2,
    ),
    Question(
      id: 'q_tech_02',
      text: 'Describe a technical decision you made and why.',
      type: QuestionType.tech,
      roles: ['Backend', 'Full Stack', 'Mobile', 'Frontend'],
      modelAnswer:
          'In a recent service, I chose to add caching because repeated queries were slowing down responses. I measured baseline latency, introduced a cache with clear invalidation rules, and monitored hit rate. This improved performance while keeping data correctness.',
      keywords: ['caching', 'measured', 'latency', 'invalidation', 'monitored', 'correctness'],
      difficulty: 3,
    ),
    Question(
      id: 'q_tech_03',
      text: 'How do you explain a complex concept to a non-technical person?',
      type: QuestionType.tech,
      roles: ['Frontend', 'Backend', 'Mobile', 'Full Stack'],
      modelAnswer:
          'I start with the problem and use a simple analogy. Then I explain trade-offs in plain language, and I check understanding with questions. If needed, I add one layer of detail at a time, without jargon.',
      keywords: ['analogy', 'trade-offs', 'plain language', 'check understanding', 'detail', 'jargon'],
      difficulty: 2,
    ),
  ];
}

