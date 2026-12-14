"""GenAI clinical data assistant: turns a free-text question about the AE dataset
into a structured Pandas filter (Prompt -> Parse -> Execute), using Gemini
through LangChain. Needs GOOGLE_API_KEY set in the environment.
"""

import json
import os

import pandas as pd
from langchain_google_genai import ChatGoogleGenerativeAI

SCHEMA = {
    "AESEV": "Severity or intensity of the adverse event. Values: MILD, MODERATE, SEVERE.",
    "AETERM": "Reported term for the adverse event, i.e. a specific condition "
              "(e.g. HEADACHE, DIARRHOEA, PRURITUS).",
    "AESOC": "Primary system organ class, i.e. the body system affected "
             "(e.g. CARDIAC DISORDERS, SKIN AND SUBCUTANEOUS TISSUE DISORDERS, "
             "NERVOUS SYSTEM DISORDERS).",
}

PROMPT_TEMPLATE = """You help a clinical safety reviewer query an adverse events dataset.
The reviewer does not know the column names. These are the columns you can filter on:

{schema}

Choose the one column that matches the question and the value to filter on.
Reply with JSON only, no other text, in this form:
{{"target_column": "<column name>", "filter_value": "<value, in upper case>"}}

Question: {question}"""


def get_llm():
    if not os.environ.get("GOOGLE_API_KEY"):
        raise RuntimeError("GOOGLE_API_KEY is not set. Set it as an environment variable "
                           "and open a new terminal.")
    model = os.environ.get("GEMINI_MODEL", "gemini-flash-lite-latest")
    return ChatGoogleGenerativeAI(model=model, temperature=0, timeout=30, max_retries=2)


class ClinicalTrialDataAgent:
    def __init__(self, data, llm=None):
        self.data = data
        self.llm = llm or get_llm()

    def build_prompt(self, question):
        schema = "\n".join(f"- {column}: {description}" for column, description in SCHEMA.items())
        return PROMPT_TEMPLATE.format(schema=schema, question=question)

    def parse_question(self, question):
        """Prompt the LLM and parse its reply into {target_column, filter_value}."""
        response = self.llm.invoke(self.build_prompt(question))
        text = response.text.strip().removeprefix("```json").removeprefix("```").removesuffix("```")
        query = json.loads(text)

        if query["target_column"] not in SCHEMA:
            raise ValueError(f"Unknown column from LLM: {query['target_column']}")
        return query

    def execute(self, query):
        """Apply the filter and return the matching unique subjects."""
        column = self.data[query["target_column"]]
        matches = column.str.contains(query["filter_value"], case=False, regex=False, na=False)
        subjects = sorted(self.data.loc[matches, "USUBJID"].unique())
        return {"n_subjects": len(subjects), "subjects": subjects}

    def ask(self, question):
        query = self.parse_question(question)
        return query, self.execute(query)
