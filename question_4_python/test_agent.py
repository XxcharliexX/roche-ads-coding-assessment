"""Run three example questions through the ClinicalTrialDataAgent."""

from pathlib import Path

import pandas as pd

from clinical_agent import ClinicalTrialDataAgent

ae = pd.read_csv(Path(__file__).parent / "adae.csv")
agent = ClinicalTrialDataAgent(ae)

print(f"LLM: {agent.llm.model}\n")

questions = [
    "Give me the subjects who had adverse events of Moderate severity",
    "Which patients had a Headache?",
    "Who had any cardiac adverse events?",
]

for question in questions:
    query, result = agent.ask(question)
    print(f"Question: {question}")
    print(f"Query:    {query}")
    print(f"Subjects: {result['n_subjects']}")
    print(f"IDs:      {', '.join(result['subjects'])}\n")
